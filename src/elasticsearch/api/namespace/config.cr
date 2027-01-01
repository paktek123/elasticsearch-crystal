require "base64"
require "openssl"
require "uri"
require "../../transport/proxy"

# Bindings used by `:ca_fingerprint`, declared only when the stdlib lacks them.
lib LibCrypto
  {% unless LibCrypto.has_method?(:x509_digest) %}
    fun x509_digest = X509_digest(x509 : X509, evp_md : EVP_MD, hash : UInt8*, len : Int32*) : Int32
  {% end %}
  {% unless LibCrypto.has_method?(:x509_store_ctx_get0_cert) %}
    fun x509_store_ctx_get0_cert = X509_STORE_CTX_get0_cert(ctx : X509_STORE_CTX) : X509
  {% end %}
  {% unless LibCrypto.has_method?(:x509_store_ctx_get0_untrusted) %}
    fun x509_store_ctx_get0_untrusted = X509_STORE_CTX_get0_untrusted(ctx : X509_STORE_CTX) : Void*
  {% end %}
  {% unless LibCrypto.has_method?(:x509_store_ctx_set0_trusted_stack) %}
    fun x509_store_ctx_set0_trusted_stack = X509_STORE_CTX_set0_trusted_stack(ctx : X509_STORE_CTX, stack : Void*)
  {% end %}
  {% unless LibCrypto.has_method?(:x509_store_ctx_set_flags) %}
    fun x509_store_ctx_set_flags = X509_STORE_CTX_set_flags(ctx : X509_STORE_CTX, flags : LibC::ULong)
  {% end %}
  # The stack functions were renamed in OpenSSL 1.1.0; LibreSSL keeps the old names.
  {% unless LibCrypto.has_method?(:sk_new_null) %}
    {% if compare_versions(OPENSSL_VERSION, "1.1.0") >= 0 %}
      fun sk_new_null = OPENSSL_sk_new_null : Void*
    {% else %}
      fun sk_new_null : Void*
    {% end %}
  {% end %}
  {% unless LibCrypto.has_method?(:sk_push) %}
    {% if compare_versions(OPENSSL_VERSION, "1.1.0") >= 0 %}
      fun sk_push = OPENSSL_sk_push(st : Void*, data : Void*) : Int32
    {% else %}
      fun sk_push(st : Void*, data : Void*) : Int32
    {% end %}
  {% end %}
end

# Used by `:client_cert` / `:client_key`; the stdlib does not bind it.
lib LibSSL
  {% unless LibSSL.has_method?(:ssl_ctx_check_private_key) %}
    fun ssl_ctx_check_private_key = SSL_CTX_check_private_key(ctx : SSLContext) : Int32
  {% end %}
end

module Elasticsearch
  module API
    module Common
      # Connection configuration (scheme, host, port, credentials and TLS options)
      # built from the client settings hash.
      #
      # Supported settings:
      #
      # * `:url`      - full URL, e.g. `https://user:pass@host:9200`. A path, as in
      #   `https://host:443/es`, is put before every request path; a query or fragment
      #   is rejected, a path cannot be combined with sniffing or `:cloud_id`, and
      #   request paths with a `.` or `..` segment are then refused
      # * `:scheme`   - `"http"` (default) or `"https"`
      # * `:host`     - defaults to `"localhost"`
      # * `:port`     - defaults to `9200`
      # * `:hosts`    - `Array(String)` of node base URLs sharing one scheme, without
      #   userinfo or path; cannot be combined with `:host`, `:port`, `:url` or `:cloud_id`
      # * `:dead_node_backoff_factor`, `:max_dead_node_backoff` - seconds (default 1 and
      #   30) a failed node is skipped: `factor * 2 ** (failures - 1)`, capped at the maximum
      # * `:max_idle_time` - seconds (default 50) a pooled connection may be idle and
      #   still be reused; 0 disables the check
      # * `:max_response_size` - bytes (default 512 MiB) a response body may have after
      #   decompression when it is read in full; for the streaming APIs, each event.
      #   `nil` or 0 disables the limit
      # * `:max_path_length` - bytes a request target (path, any path of `:url` and
      #   query string, percent-encoded as sent) may have; a longer one raises
      #   `ArgumentError` and is not sent. No check when unset or `nil`
      # * `:compression` - gzip request bodies (default `false`, `true` with
      #   `:server_mode => :serverless`)
      # * `:compression_level` - gzip level of compressed request bodies, 0 (no
      #   compression) to 9 (smallest); zlib's default when unset. It does not turn
      #   `:compression` on
      # * `:max_retries` - times a failed request is retried on the next node (default 3,
      #   0 disables); POST is only retried when no connection could be opened
      # * `:retry_on_status` - `Array(Int32)` of 4xx/5xx statuses to retry (default
      #   429, 502, 503, 504)
      # * `:retry_on_timeout` - also retry after a timeout (default `false`)
      # * `:retry_backoff_base`, `:retry_backoff_cap` - seconds (default 0); when both
      #   are above 0, retry `n` waits a random `0..min(cap, base * 2 ** (n - 1))`
      # * `:sniff_on_start`, `:sniff_on_node_failure` - replace the nodes with those the
      #   cluster reports, before the first request / after a node failed (default `false`)
      # * `:sniff_interval` - seconds between background sniffs (default none)
      # * `:sniff_timeout` - seconds for one sniff request (default 1)
      # * `:min_delay_between_sniffing` - seconds (default 10)
      #   Sniffing cannot be combined with `:cloud_id` or `:server_mode => :serverless`.
      # * `:user`, `:password` - credentials for HTTP basic authentication
      # * `:token_provider` - an `Elasticsearch::TokenProvider` asked for a bearer token
      #   on each request
      # * `:ca_file`  - path to a CA certificate bundle used to verify the server
      # * `:verify`   - verify the server certificate (default `true`)
      # * `:ca_fingerprint` - SHA-256 fingerprint (hex, colons optional, case-insensitive)
      #   of a certificate in the server's chain, e.g. the CA printed by the ES setup.
      #   Requires `https`; cannot be combined with `:ca_file` or `:verify => false`.
      #   The system CA store is not consulted. A pin of the server certificate accepts
      #   exactly that certificate (expiry and hostname are not checked). A pin of a CA
      #   requires the server certificate to be issued by it, unexpired and valid for
      #   the hostname.
      # * `:client_cert`, `:client_key` - paths to a PEM client certificate (chain) and
      #   its unencrypted private key, for mutual TLS. Set both or neither; requires `https`.
      # * `:proxy` - `http://[user:password@]host[:port]` of an HTTP proxy for every node:
      #   `CONNECT` tunnel for `https`, absolute-form requests for `http`
      # * `:allow_insecure_auth` - allow credentials over plain `http` (default `false`)
      # * `:server_mode` - `:stack` (default) or `:serverless` for Elastic Cloud Serverless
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

        # `X509_V_FLAG_PARTIAL_CHAIN`: lets a pinned intermediate act as trust anchor.
        PARTIAL_CHAIN_FLAG = 0x80000

        # TLS context for `:ca_fingerprint`. It holds the pinned digest so that the
        # bytes live as long as the OpenSSL context that points to them.
        class PinnedContext < OpenSSL::SSL::Context::Client
          def initialize(@pinned : Bytes)
            super()
            LibSSL.ssl_ctx_set_cert_verify_callback(to_unsafe,
              ->(store : LibCrypto::X509_STORE_CTX, arg : Void*) { Config.verify_pinned(store, arg) },
              @pinned.to_unsafe.as(Void*))
          end
        end

        # Default of `:max_response_size`: 512 MiB.
        MAX_RESPONSE_SIZE = 512 * 1024 * 1024

        getter scheme : String
        getter host : String
        getter port : Int32
        # Path of `:url` without its trailing slash, e.g. `"/es"`; empty when there is none.
        getter path_prefix : String
        # `{host, port}` of every node; `host` and `port` are those of the first.
        getter nodes : Array({String, Int32})
        getter dead_node_backoff_factor : Float64
        getter max_dead_node_backoff : Float64
        getter max_idle_time : Float64
        # Bytes, nil for no limit.
        getter max_response_size : Int32?
        # Bytes of a request target, nil for no limit.
        getter max_path_length : Int32?
        # Gzip level of request bodies, nil for the default.
        getter compression_level : Int32?
        getter max_retries : Int32
        getter retry_on_status : Array(Int32)
        getter? retry_on_timeout : Bool
        getter retry_backoff_base : Float64
        getter retry_backoff_cap : Float64
        getter? sniff_on_start : Bool
        getter? sniff_on_node_failure : Bool
        getter sniff_interval : Float64?
        getter sniff_timeout : Float64
        getter min_delay_between_sniffing : Float64
        getter user : String?
        getter ca_file : String?
        getter client_cert : String?
        getter client_key : String?
        getter proxy : Elasticsearch::Transport::Proxy?
        getter? verify : Bool
        getter? serverless : Bool

        @password : String?
        @ca_fingerprint : Bytes?
        @effective : Settings

        # Converts any symbol-keyed hash (e.g. `{:host => "localhost", :port => 9200}`,
        # typed `Hash(Symbol, String | Int32)`) into `Settings`.
        def self.normalize(hash : Hash(Symbol, _)) : Settings
          settings = Settings.new
          # Deep copy: nested values such as the `:headers` hash must not be shared with the caller.
          # Symbol values (such as `:server_mode => :serverless`) are stored as Strings: settings
          # are read as Strings, and `Settings` has no Symbol value type.
          hash.each do |key, value|
            if value.nil?
              # the same as unset
              next if key == :max_path_length
              # `Settings` has no nil: 0 also means no limit
              raise ArgumentError.new("#{key.inspect} must not be nil") unless key == :max_response_size
              settings[key] = 0
              next
            end
            # Instrumentation and token provider objects are shared with the caller, not copied.
            settings[key] = case value
                            when Elasticsearch::Instrumentation then value
                            when Elasticsearch::TokenProvider   then value
                            when Symbol                         then value.to_s
                            else                                     value.clone
                            end
          end
          settings
        end

        def initialize(settings : Settings)
          url_scheme = nil
          url_host = nil
          url_port = nil
          url_user = nil
          url_password = nil
          hosts_scheme = nil
          hosts = nil
          path_prefix = ""

          if settings.has_key?(:hosts)
            hosts_scheme, hosts = parse_hosts(settings)
          end

          if url = settings[:url]?
            uri = URI.parse(url.to_s)
            url_scheme = uri.scheme
            url_host = uri.hostname
            url_port = uri.port
            path_prefix = path_prefix_from(uri)
            # URI.parse already form-decodes user/password (turning "+" into a
            # space), so read the raw userinfo and percent-decode it (RFC 3986).
            if info = uri.userinfo
              raw_user, sep, raw_pass = info.partition(':')
              url_user = URI.decode(raw_user)
              url_password = URI.decode(raw_pass) unless sep.empty?
              if !path_prefix.empty? && raw_pass.includes?('@')
                raise ArgumentError.new(":url password must be percent-encoded when the URL has a path")
              end
            end
          end

          # Explicit settings win over the values found in :url.
          effective = Settings.new
          settings.each { |key, value| effective[key] = value }
          effective[:scheme] = hosts_scheme if hosts_scheme
          effective[:scheme] = url_scheme if !effective.has_key?(:scheme) && url_scheme
          effective[:user] = url_user if !effective.has_key?(:user) && url_user
          effective[:password] = url_password if !effective.has_key?(:password) && url_password
          effective[:port] = url_port if !effective.has_key?(:port) && url_port
          if !effective.has_key?(:host) && url_host && !effective.has_key?(:cloud_id)
            effective[:host] = url_host
          end
          unless hosts
            effective[:host] = "localhost" unless effective.has_key?(:host) || effective.has_key?(:cloud_id)
            effective[:port] = 9200 unless effective.has_key?(:port)
          end

          # Auth owns the policy: scheme default, credential rules, Cloud ID and conflicts.
          Elasticsearch::API::Auth.validate!(effective)
          @effective = effective

          if (hook = effective[:instrumentation]?) && !hook.is_a?(Elasticsearch::Instrumentation)
            raise ArgumentError.new(":instrumentation must be an Elasticsearch::Instrumentation, got #{hook.class}")
          end

          @scheme = Elasticsearch::API::Auth.scheme(effective).downcase
          @nodes = if hosts
                     hosts
                   elsif cloud_id = effective[:cloud_id]?
                     [Elasticsearch::API::Auth.parse_cloud_id(cloud_id.to_s)]
                   else
                     [{host_from(effective[:host]), port_from(effective[:port]?) || 9200}]
                   end
          @host, @port = @nodes.first
          @path_prefix = path_prefix
          @dead_node_backoff_factor = backoff_from(effective, :dead_node_backoff_factor, 1.0)
          @max_dead_node_backoff = backoff_from(effective, :max_dead_node_backoff, 30.0)
          @max_idle_time = non_negative_from(effective, :max_idle_time, 50.0)
          @max_response_size = max_response_size_from(effective[:max_response_size]?)
          @max_path_length = max_path_length_from(effective[:max_path_length]?)
          @compression_level = compression_level_from(effective[:compression_level]?)
          @max_retries = max_retries_from(effective[:max_retries]?)
          @retry_on_status = retry_on_status_from(effective[:retry_on_status]?)
          @retry_on_timeout = flag_from(effective, :retry_on_timeout)
          @retry_backoff_base = non_negative_from(effective, :retry_backoff_base, 0.0)
          @retry_backoff_cap = non_negative_from(effective, :retry_backoff_cap, 0.0)
          if 0 < @retry_backoff_cap < @retry_backoff_base
            raise ArgumentError.new(":retry_backoff_cap must not be below :retry_backoff_base")
          end
          @sniff_on_start = flag_from(effective, :sniff_on_start)
          @sniff_on_node_failure = flag_from(effective, :sniff_on_node_failure)
          @sniff_interval = positive_from(effective, :sniff_interval)
          @sniff_timeout = positive_from(effective, :sniff_timeout) || 1.0
          @min_delay_between_sniffing = backoff_from(effective, :min_delay_between_sniffing, 10.0)
          @user = effective[:user]?.try(&.to_s)
          @password = effective[:password]?.try(&.to_s)
          @ca_file = effective[:ca_file]?.try(&.to_s)
          @verify = bool_from(effective[:verify]?)
          @serverless = serverless_from(effective[:server_mode]?)
          if (@sniff_on_start || @sniff_on_node_failure || @sniff_interval) && (@serverless || effective.has_key?(:cloud_id))
            raise ArgumentError.new("Sniffing cannot be used with `:cloud_id` or `:server_mode => :serverless`")
          end
          if !@path_prefix.empty? && effective.has_key?(:cloud_id)
            raise ArgumentError.new("A path in `:url` cannot be used with `:cloud_id`")
          end
          if !@path_prefix.empty? && (@sniff_on_start || @sniff_on_node_failure || @sniff_interval)
            raise ArgumentError.new("Sniffing cannot be used with a path in `:url`, as published node addresses carry none")
          end
          @proxy = effective[:proxy]?.try { |value| Elasticsearch::Transport::Proxy.parse(value) }
          @ca_fingerprint = fingerprint_from(effective[:ca_fingerprint]?)
          if @ca_fingerprint && @scheme != "https"
            raise ArgumentError.new("`:ca_fingerprint` requires the https scheme")
          end
          if @ca_fingerprint && !@verify
            raise ArgumentError.new("`:ca_fingerprint` cannot be combined with `:verify => false`")
          end
          if @ca_fingerprint && @ca_file
            raise ArgumentError.new("`:ca_fingerprint` cannot be combined with `:ca_file`")
          end

          @client_cert = effective[:client_cert]?.try(&.to_s)
          @client_key = effective[:client_key]?.try(&.to_s)
          if @client_cert.nil? != @client_key.nil?
            raise ArgumentError.new("`:client_cert` and `:client_key` must be set together")
          end
          if @client_cert
            raise ArgumentError.new("`:client_cert` and `:client_key` require the https scheme") unless https?
            # The pool builds its context lazily, so load the files now to fail early.
            apply_client_cert(OpenSSL::SSL::Context::Client.new)
          end

          if @scheme == "https" && !@verify
            Elasticsearch::Log.warn { "TLS certificate and hostname verification are disabled (:verify => false)" }
          end

          effective[:headers]?.as?(Hash(String, String)).try { |headers| check_authorization_scheme(headers) }
        end

        # Time to wait before retry number `retry` (1 for the first): random, between
        # 0 and `min(cap, base * 2 ** (retry - 1))` seconds ("full jitter"). Nil
        # unless both `:retry_backoff_base` and `:retry_backoff_cap` are above 0.
        def retry_delay(retry : Int32, random : Random? = nil) : Time::Span?
          return unless @retry_backoff_base > 0 && @retry_backoff_cap > 0
          limit = Math.min(@retry_backoff_cap, @retry_backoff_base * 2.0 ** (retry - 1))
          (random ? random.rand(0.0..limit) : rand(0.0..limit)).seconds
        end

        def https? : Bool
          @scheme == "https"
        end

        # Opt-in flag for credentials over plain http (see Auth.insecure_allowed?).
        def allow_insecure_auth? : Bool
          Elasticsearch::API::Auth.insecure_allowed?(@effective)
        end

        # Raises `ArgumentError` for an `Authorization` entry over plain http, as for the
        # other auth settings, unless `:allow_insecure_auth` is set.
        def check_authorization_scheme(headers : Hash(String, String)) : Nil
          return if https? || allow_insecure_auth?
          if headers.any? { |name, _| name.downcase == "authorization" }
            raise ArgumentError.new("Refusing to send an Authorization header over plain http; use :scheme => \"https\" or set :allow_insecure_auth => true")
          end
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
        # With `:ca_fingerprint` the certificate chain is checked against the pinned
        # certificate only (see `verify_pinned`).
        def tls_context : OpenSSL::SSL::Context::Client?
          return nil unless https?
          if pinned = @ca_fingerprint
            return apply_client_cert(PinnedContext.new(pinned))
          end
          context = OpenSSL::SSL::Context::Client.new
          if ca = @ca_file
            context.ca_certificates = ca
          end
          context.verify_mode = OpenSSL::SSL::VerifyMode::NONE unless @verify
          apply_client_cert(context)
        end

        # Presents `:client_cert` / `:client_key`, when set, and returns `context`.
        # OpenSSL reads the files itself; their contents never pass through this class.
        private def apply_client_cert(context : OpenSSL::SSL::Context::Client) : OpenSSL::SSL::Context::Client
          if (cert = @client_cert) && (key = @client_key)
            load_pem(:client_cert, cert) { context.certificate_chain = cert }
            load_pem(:client_key, key) { context.private_key = key }
            # OpenSSL only compares the key with a certificate of the same type while loading.
            unless LibSSL.ssl_ctx_check_private_key(context.to_unsafe) == 1
              raise load_error(:client_key, key)
            end
          end
          context
        end

        private def load_pem(setting : Symbol, path : String, &)
          yield
        rescue OpenSSL::Error
          raise load_error(setting, path)
        end

        # `path` may be the private key itself (PEM, base64, ...) given by mistake, so it
        # is only echoed when it names an existing file.
        private def load_error(setting : Symbol, path : String) : ArgumentError
          if Elasticsearch::API::Auth.pem_text?(path)
            return ArgumentError.new("Cannot load :#{setting}: expected a file path, not PEM text")
          end
          unless File.exists?(path)
            return ArgumentError.new("Cannot load :#{setting}: no file at the given path (value not shown)")
          end
          ArgumentError.new("Cannot load :#{setting} from #{path.inspect}: " \
                            "unreadable, not PEM or not matching the certificate")
        end

        # Certificate verify callback body for `:ca_fingerprint`; returns 1 to accept.
        # `pinned` points to FINGERPRINT_SIZE bytes; it is a plain function so that it
        # can be passed to OpenSSL as a C callback.
        #
        # The server certificate is accepted when it has the pinned SHA-256 digest.
        # Otherwise the presented certificate with that digest becomes the only trust
        # anchor and OpenSSL verifies the server certificate against it, including
        # signatures, validity period and hostname.
        def self.verify_pinned(store : LibCrypto::X509_STORE_CTX, pinned : Void*) : Int32
          expected = Bytes.new(pinned.as(UInt8*), FINGERPRINT_SIZE)
          leaf = LibCrypto.x509_store_ctx_get0_cert(store)
          return 1 if digest_matches?(leaf, expected)

          presented = LibCrypto.x509_store_ctx_get0_untrusted(store)
          return 0 unless presented
          LibCrypto.sk_num(presented).times do |i|
            cert = LibCrypto.sk_value(presented, i).as(LibCrypto::X509)
            return verify_with_anchor(store, cert) if digest_matches?(cert, expected)
          end
          0
        end

        private def self.digest_matches?(cert : LibCrypto::X509, expected : Bytes) : Bool
          digest = Bytes.new(FINGERPRINT_SIZE)
          length = FINGERPRINT_SIZE
          LibCrypto.x509_digest(cert, LibCrypto.evp_sha256, digest.to_unsafe, pointerof(length)) == 1 && digest == expected
        end

        private def self.verify_with_anchor(store : LibCrypto::X509_STORE_CTX, anchor : LibCrypto::X509) : Int32
          trusted = LibCrypto.sk_new_null
          return 0 unless trusted
          begin
            return 0 if LibCrypto.sk_push(trusted, anchor.as(Void*)) == 0
            LibCrypto.x509_store_ctx_set0_trusted_stack(store, trusted)
            LibCrypto.x509_store_ctx_set_flags(store, PARTIAL_CHAIN_FLAG)
            LibCrypto.x509_verify_cert(store) == 1 ? 1 : 0
          ensure
            LibCrypto.x509_store_ctx_set0_trusted_stack(store, Pointer(Void).null)
            # Frees the stack only; the certificate belongs to the handshake.
            LibCrypto.sk_free(trusted)
          end
        end

        def inspect(io : IO) : Nil
          io << "#<" << self.class.name << " " << base_url
          @nodes.skip(1).each { |(host, port)| io << " " << @scheme << "://" << host << ":" << port }
          io << " user=" << @user.inspect if @user
          io << " password=[REDACTED]" if @password
          io << " ca_file=" << @ca_file.inspect if @ca_file
          inspect_path(io, "client_cert", @client_cert)
          inspect_path(io, "client_key", @client_key)
          io << " verify=" << @verify
          @proxy.try { |proxy| io << " proxy=" << proxy }
          io << ">"
        end

        def to_s(io : IO) : Nil
          inspect(io)
        end

        # `pp` would otherwise print the instance variables, credentials included.
        def pretty_print(pp) : Nil
          pp.text(inspect)
        end

        private def inspect_path(io : IO, name : String, path : String?) : Nil
          return unless path
          io << " " << name << "="
          Elasticsearch::API::Auth.pem_text?(path) ? (io << "[REDACTED]") : path.inspect(io)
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

        # The normalized path of `:url`. Messages never quote the URL, which may
        # contain credentials.
        private def path_prefix_from(uri : URI) : String
          if uri.query || uri.fragment
            raise ArgumentError.new(":url must not have a query or fragment")
          end
          # Without a host (`"localhost"`), what parses as a path is not one
          return "" if uri.host.to_s.empty?
          path = uri.path.strip('/')
          if path.each_char.any? { |char| char.whitespace? || char.control? }
            raise ArgumentError.new(":url path must be percent-encoded")
          end
          # An unencoded "@" or "/" in the password leaves an "@" in the path or host
          if path.includes?('@') || (!path.empty? && uri.host.to_s.includes?('@'))
            raise ArgumentError.new(":url must percent-encode \"@\" and \"/\" in the password, and \"@\" in the path")
          end
          path.empty? ? "" : "/#{path}"
        end

        # The scheme and `{host, port}` pairs of `:hosts`. Messages name an entry by
        # its position only, since a URL may contain credentials.
        private def parse_hosts(settings : Settings) : {String, Array({String, Int32})}
          if {:host, :port, :url, :cloud_id}.any? { |key| settings.has_key?(key) }
            raise ArgumentError.new(":hosts cannot be combined with :host, :port, :url or :cloud_id")
          end
          urls = settings[:hosts]?.as?(Array(String))
          if urls.nil? || urls.empty?
            raise ArgumentError.new(":hosts must be a non-empty Array(String) of URLs")
          end

          schemes = [] of String
          nodes = urls.map_with_index do |url, index|
            uri = begin
              URI.parse(url)
            rescue URI::Error
              nil
            end
            if uri && uri.userinfo
              raise ArgumentError.new(":hosts entry #{index} has userinfo; use the :user and :password settings")
            end
            scheme = uri.try(&.scheme).to_s.downcase
            host = uri.try(&.hostname).to_s
            port = uri.try(&.port) || 9200
            unless uri && (scheme == "http" || scheme == "https") && !host.empty? &&
                   (1..65535).includes?(port) && uri.path.in?("", "/") && !uri.query && !uri.fragment
              raise ArgumentError.new(":hosts entry #{index} is not a valid URL, expected http(s)://host[:port]")
            end
            schemes << scheme
            {host, port}
          end

          scheme = schemes.first
          unless schemes.all?(scheme) && (settings[:scheme]?.try(&.to_s.downcase) || scheme) == scheme
            raise ArgumentError.new("All :hosts entries (and :scheme, when set) must use the same scheme")
          end
          {scheme, nodes}
        end

        private def backoff_from(settings : Settings, key : Symbol, default : Float64) : Float64
          return default unless value = settings[key]?
          seconds = value.to_s.to_f?
          unless seconds && seconds.finite? && seconds >= 0
            raise ArgumentError.new("#{key.inspect} must be a number of seconds, 0 or more")
          end
          seconds
        end

        # Unlike `backoff_from`, `false` is rejected rather than taken as unset.
        private def non_negative_from(settings : Settings, key : Symbol, default : Float64) : Float64
          value = settings[key]?
          return default if value.nil?
          seconds = value.to_s.to_f?
          unless seconds && seconds.finite? && seconds >= 0
            raise ArgumentError.new("#{key.inspect} must be a number of seconds, 0 or more, got #{value.inspect}")
          end
          seconds
        end

        private def max_response_size_from(value) : Int32?
          return MAX_RESPONSE_SIZE if value.nil?
          size = case value
                 when Int32  then value
                 when String then value.to_i?
                 end
          unless size && size >= 0
            raise ArgumentError.new(":max_response_size must be nil or an integer number of bytes, 0 to #{Int32::MAX}, got #{value.inspect}")
          end
          size unless size == 0
        end

        private def max_path_length_from(value) : Int32?
          return if value.nil?
          length = case value
                   when Int32  then value
                   when String then value.to_i?
                   end
          unless length && length > 0
            raise ArgumentError.new(":max_path_length must be nil or an integer number of bytes, 1 to #{Int32::MAX}, got #{value.inspect}")
          end
          length
        end

        private def compression_level_from(value) : Int32?
          return if value.nil?
          level = case value
                  when Int32  then value
                  when String then value.to_i?
                  end
          unless level && 0 <= level <= 9
            raise ArgumentError.new(":compression_level must be an integer from 0 to 9, got #{value.inspect}")
          end
          level
        end

        private def max_retries_from(value) : Int32
          return 3 if value.nil?
          count = case value
                  when Int32  then value
                  when String then value.to_i?
                  end
          unless count && count >= 0
            raise ArgumentError.new(":max_retries must be an integer, 0 or more, got #{value.inspect}")
          end
          count
        end

        private def retry_on_status_from(value) : Array(Int32)
          return [429, 502, 503, 504] if value.nil?
          statuses = value.as?(Array(Int32))
          unless statuses && statuses.all? { |status| 400 <= status <= 599 }
            raise ArgumentError.new(":retry_on_status must be an Array(Int32) of 4xx/5xx statuses, got #{value.inspect}")
          end
          statuses
        end

        private def flag_from(settings : Settings, key : Symbol) : Bool
          case value = settings[key]?
          when true, "true"        then true
          when nil, false, "false" then false
          else
            raise ArgumentError.new("#{key.inspect} must be true or false, got #{value.inspect}")
          end
        end

        private def positive_from(settings : Settings, key : Symbol) : Float64?
          return unless value = settings[key]?
          seconds = value.to_s.to_f?
          unless seconds && seconds.finite? && seconds > 0
            raise ArgumentError.new("#{key.inspect} must be a number of seconds, more than 0")
          end
          seconds
        end

        # A host name or address only; user and password have their own settings.
        private def host_from(value) : String
          host = value.to_s
          if host.includes?('@')
            raise ArgumentError.new("The host must not contain \"@\"; percent-encode it in the password of :url, or use :user and :password")
          end
          host
        end

        private def port_from(value) : Int32?
          case value
          when Int32  then value
          when String then value.to_i? || raise ArgumentError.new("Invalid port #{value.inspect}")
          else             nil
          end
        end

        private def serverless_from(value) : Bool
          case value
          when Nil, "stack" then false
          when "serverless" then true
          else
            raise ArgumentError.new(":server_mode must be :stack or :serverless, got #{value.inspect}")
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
