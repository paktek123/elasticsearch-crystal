require "base64"
require "openssl"
require "uri"

lib LibCrypto
  # Certificates the peer presented during verification (OpenSSL 1.1+/3).
  fun x509_store_ctx_get0_untrusted = X509_STORE_CTX_get0_untrusted(ctx : X509_STORE_CTX) : Void*
end

module Elasticsearch
  module API
    module Common
      # Connection configuration (scheme, host, port, credentials and TLS options)
      # built from the client settings hash.
      #
      # Supported settings:
      #
      # * `:url`      - full URL, e.g. `https://user:pass@host:9200`
      # * `:scheme`   - `"http"` (default) or `"https"`
      # * `:host`     - defaults to `"localhost"`
      # * `:port`     - defaults to `9200`
      # * `:user`, `:password` - credentials for HTTP basic authentication
      # * `:ca_file`  - path to a CA certificate bundle used to verify the server
      # * `:verify`   - verify the server certificate (default `true`)
      # * `:ca_fingerprint` - SHA-256 fingerprint (hex, colons optional, case-insensitive)
      #   of a certificate in the server's chain, e.g. the CA printed by the ES setup.
      #   Requires `https`. When set, the handshake passes only if a presented certificate
      #   matches; CA trust (`:ca_file`, the system store) and the hostname are not checked.
      # * `:allow_insecure_auth` - allow credentials over plain `http` (default `false`)
      #
      # `:ca_file` is trusted in addition to the system CA store, it does not
      # replace it.
      #
      # Credentials are refused over plain `http` (they would be sent in cleartext)
      # unless `:allow_insecure_auth => true` is set, e.g. for a local development
      # cluster. Use `https` whenever credentials are configured.
      #
      # Explicit settings take precedence over the values found in `:url`.
      # Credentials are never included in `inspect` / `to_s` output or in
      # exceptions raised by this class.
      class Config
        # Digest length of SHA-256, the only fingerprint algorithm accepted.
        FINGERPRINT_SIZE = 32

        getter scheme : String
        getter host : String
        getter port : Int32
        getter user : String?
        getter ca_file : String?
        getter? verify : Bool

        @password : String?
        @ca_fingerprint : Bytes?
        @effective : Settings

        # Converts any symbol-keyed hash (e.g. `{:host => "localhost", :port => 9200}`,
        # typed `Hash(Symbol, String | Int32)`) into `Settings`.
        def self.normalize(hash : Hash(Symbol, _)) : Settings
          settings = Settings.new
          # Deep copy: nested values such as the `:headers` hash must not be shared with the caller.
          hash.each { |key, value| settings[key] = value.clone }
          settings
        end

        def initialize(settings : Settings)
          url_scheme = nil
          url_host = nil
          url_port = nil
          url_user = nil
          url_password = nil

          if url = settings[:url]?
            uri = URI.parse(url.to_s)
            url_scheme = uri.scheme
            url_host = uri.hostname
            url_port = uri.port
            # URI.parse already form-decodes user/password (turning "+" into a
            # space), so read the raw userinfo and percent-decode it (RFC 3986).
            if info = uri.userinfo
              raw_user, sep, raw_pass = info.partition(':')
              url_user = URI.decode(raw_user)
              url_password = URI.decode(raw_pass) unless sep.empty?
            end
          end

          # Explicit settings win over the values found in :url.
          effective = Settings.new
          settings.each { |key, value| effective[key] = value }
          effective[:scheme] = url_scheme if !effective.has_key?(:scheme) && url_scheme
          effective[:user] = url_user if !effective.has_key?(:user) && url_user
          effective[:password] = url_password if !effective.has_key?(:password) && url_password
          effective[:port] = url_port if !effective.has_key?(:port) && url_port
          if !effective.has_key?(:host) && url_host && !effective.has_key?(:cloud_id)
            effective[:host] = url_host
          end
          effective[:host] = "localhost" unless effective.has_key?(:host) || effective.has_key?(:cloud_id)
          effective[:port] = 9200 unless effective.has_key?(:port)

          # Auth owns the policy: scheme default, credential rules, Cloud ID and conflicts.
          Elasticsearch::API::Auth.validate!(effective)
          @effective = effective

          @scheme = Elasticsearch::API::Auth.scheme(effective).downcase
          if cloud_id = effective[:cloud_id]?
            @host, @port = Elasticsearch::API::Auth.parse_cloud_id(cloud_id.to_s)
          else
            @host = effective[:host].to_s
            @port = port_from(effective[:port]?) || 9200
          end
          @user = effective[:user]?.try(&.to_s)
          @password = effective[:password]?.try(&.to_s)
          @ca_file = effective[:ca_file]?.try(&.to_s)
          @verify = bool_from(effective[:verify]?)
          @ca_fingerprint = fingerprint_from(effective[:ca_fingerprint]?)
          if @ca_fingerprint && @scheme != "https"
            raise ArgumentError.new("`:ca_fingerprint` requires the https scheme")
          end

          if @scheme == "https" && !@verify
            Elasticsearch::Log.warn { "TLS certificate and hostname verification are disabled (:verify => false)" }
          end
        end

        def https? : Bool
          @scheme == "https"
        end

        # Opt-in flag for credentials over plain http (see Auth.insecure_allowed?).
        def allow_insecure_auth? : Bool
          Elasticsearch::API::Auth.insecure_allowed?(@effective)
        end

        # Base URL without credentials, e.g. `https://localhost:9200`
        def base_url : String
          "#{@scheme}://#{@host}:#{@port}"
        end

        # Value for the `Authorization` header, or nil when no auth is configured.
        # API keys and bearer tokens come from Auth; basic auth is built here.
        def authorization_header : String?
          if header = Elasticsearch::API::Auth.authorization_header(@effective)
            return header
          end
          user = @user
          return nil unless user
          "Basic #{Base64.strict_encode("#{user}:#{@password}")}"
        end

        # The configured `:ca_fingerprint` as lowercase hex, nil when not set.
        def ca_fingerprint : String?
          @ca_fingerprint.try { |bytes| bytes.hexstring }
        end

        # Builds the TLS context for https connections, nil for plain http.
        #
        # With `:ca_fingerprint` the context accepts a chain only when one of its
        # certificates has the pinned SHA-256 digest (see `fingerprint_match?`).
        def tls_context : OpenSSL::SSL::Context::Client?
          return nil unless https?
          context = OpenSSL::SSL::Context::Client.new
          if pinned = @ca_fingerprint
            context.verify_mode = OpenSSL::SSL::VerifyMode::PEER
            # The digest bytes are owned by this config. The pool keeps the config's
            # client alive, so the pointer stays valid for the context's lifetime.
            LibSSL.ssl_ctx_set_cert_verify_callback(context.to_unsafe,
              ->(store : LibCrypto::X509_STORE_CTX, arg : Void*) { Config.fingerprint_match?(store, arg) },
              pinned.to_unsafe.as(Void*))
            return context
          end
          if ca = @ca_file
            context.ca_certificates = ca
          end
          context.verify_mode = OpenSSL::SSL::VerifyMode::NONE unless @verify
          context
        end

        # Certificate verify callback body for `:ca_fingerprint`. Passes (1) when the
        # current certificate or one the peer presented has the pinned SHA-256 digest.
        # `pinned` points to FINGERPRINT_SIZE bytes; it is a plain function so that it
        # can be passed to OpenSSL as a C callback.
        def self.fingerprint_match?(store : LibCrypto::X509_STORE_CTX, pinned : Void*) : Int32
          expected = Bytes.new(pinned.as(UInt8*), FINGERPRINT_SIZE)
          candidates = [] of LibCrypto::X509
          if current = LibCrypto.x509_store_ctx_get_current_cert(store)
            candidates << current
          end
          if presented = LibCrypto.x509_store_ctx_get0_untrusted(store)
            LibCrypto.sk_num(presented).times { |i| candidates << LibCrypto.sk_value(presented, i).as(LibCrypto::X509) }
          end
          digest = Bytes.new(FINGERPRINT_SIZE)
          candidates.each do |cert|
            length = FINGERPRINT_SIZE
            next unless LibCrypto.x509_digest(cert, LibCrypto.evp_sha256, digest.to_unsafe, pointerof(length)) == 1
            return 1 if digest == expected
          end
          0
        end

        def inspect(io : IO) : Nil
          io << "#<" << self.class.name << " " << base_url
          io << " user=" << @user.inspect if @user
          io << " password=[REDACTED]" if @password
          io << " ca_file=" << @ca_file.inspect if @ca_file
          io << " verify=" << @verify
          io << ">"
        end

        def to_s(io : IO) : Nil
          inspect(io)
        end

        # Parses `:ca_fingerprint`: 64 hex digits, colons optional, any case.
        private def fingerprint_from(value) : Bytes?
          return nil if value.nil?
          hex = value.to_s.delete(':').downcase
          unless hex.matches?(/\A[0-9a-f]{64}\z/)
            raise ArgumentError.new("Invalid :ca_fingerprint (expected 64 hex digits, colons optional)")
          end
          hex.hexbytes
        end

        private def port_from(value) : Int32?
          case value
          when Int32  then value
          when String then value.to_i? || raise ArgumentError.new("Invalid port #{value.inspect}")
          else             nil
          end
        end

        private def bool_from(value) : Bool
          case value
          when Nil    then true
          when Bool   then value
          when String then !{"false", "0", "no", "off"}.includes?(value.downcase)
          else             true
          end
        end
      end
    end
  end
end
