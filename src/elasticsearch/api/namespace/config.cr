require "base64"
require "openssl"
require "uri"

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
        getter scheme : String
        getter host : String
        getter port : Int32
        getter user : String?
        getter ca_file : String?
        getter? verify : Bool

        @password : String?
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

        # Builds the TLS context for https connections, nil for plain http.
        def tls_context : OpenSSL::SSL::Context::Client?
          return nil unless https?
          context = OpenSSL::SSL::Context::Client.new
          if ca = @ca_file
            context.ca_certificates = ca
          end
          context.verify_mode = OpenSSL::SSL::VerifyMode::NONE unless @verify
          context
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
