require "base64"
require "../token_provider"

module Elasticsearch
  module API
    # Authentication helpers: API key, bearer token, token provider and Elastic Cloud ID.
    #
    # Supported settings:
    #   :api_key       - encoded API key string, or the secret when :api_key_id is also given
    #   :api_key_id    - API key id; the client base64-encodes "id:api_key"
    #   :bearer_token  - service account / OAuth token
    #   :token_provider - Elasticsearch::TokenProvider asked for a bearer token on each request;
    #                     cannot be combined with other credentials or an Authorization header
    #   :cloud_id      - "name:base64(host[:port]$es_uuid[:port]$kibana_uuid)", always uses https
    #   :scheme        - "http" or "https"; defaults to https when credentials are set, else http
    #   :user, :password - HTTP basic auth (cannot be combined with :api_key or :bearer_token)
    #   :allow_insecure_auth - must be true (or "true", "1", "yes") to send credentials over plain http
    module Auth
      DEFAULT_CLOUD_PORT = 443

      REDACTED_KEYS = [:api_key, :bearer_token, :password]

      # Raises ArgumentError when the auth settings are invalid or conflict.
      def self.validate!(settings) : Nil
        api_key_id = settings[:api_key_id]?
        api_key = settings[:api_key]?
        bearer = settings[:bearer_token]?

        if api_key_id && !api_key
          raise ArgumentError.new("Setting :api_key_id requires :api_key")
        end

        if api_key && bearer
          raise ArgumentError.new("Only one of :api_key or :bearer_token can be set, not both")
        end

        if settings[:user]? && (api_key || bearer)
          raise ArgumentError.new("Basic auth (:user) cannot be combined with :api_key or :bearer_token")
        end

        validate_token_provider!(settings)

        {:api_key, :api_key_id, :bearer_token}.each do |key|
          if (value = settings[key]?) && value.to_s.empty?
            raise ArgumentError.new("Setting #{key.inspect} must not be empty")
          end
        end

        if settings[:cloud_id]? && settings[:host]?
          raise ArgumentError.new("Only one of :cloud_id or :host can be set, not both")
        end

        if settings[:cloud_id]?
          parse_cloud_id(settings[:cloud_id].to_s)
        end

        scheme = scheme(settings)
        unless scheme == "http" || scheme == "https"
          raise ArgumentError.new("Setting :scheme must be \"http\" or \"https\"")
        end

        if scheme == "http" && credentials?(settings) && !insecure_allowed?(settings)
          raise ArgumentError.new("Refusing to send credentials over plain http; use :scheme => \"https\" or set :allow_insecure_auth => true")
        end
      end

      def self.credentials?(settings) : Bool
        !!(settings[:api_key]? || settings[:bearer_token]? || settings[:user]? || settings[:token_provider]?)
      end

      # Messages never include the value: a token may have been passed by mistake.
      private def self.validate_token_provider!(settings) : Nil
        return unless provider = settings[:token_provider]?

        unless provider.is_a?(Elasticsearch::TokenProvider)
          raise ArgumentError.new(":token_provider must be an Elasticsearch::TokenProvider, got #{provider.class}")
        end

        if settings[:api_key]? || settings[:bearer_token]? || settings[:user]?
          raise ArgumentError.new(":token_provider cannot be combined with :api_key, :bearer_token or :user")
        end

        if (headers = settings[:headers]?) && headers.is_a?(Hash) && headers.keys.any? { |name| name.to_s.downcase == "authorization" }
          raise ArgumentError.new(":token_provider cannot be combined with an Authorization entry in :headers")
        end
      end

      # "Bearer <token>" from the provider. Raises ArgumentError, without the value,
      # for a token that is empty, blank or not valid in a header.
      def self.bearer_header(provider : Elasticsearch::TokenProvider) : String
        token = provider.token
        if token.blank?
          raise ArgumentError.new(":token_provider returned an empty or blank token")
        end
        # Checked here because the stdlib error would quote the offending character.
        if token.each_char.any?(&.control?)
          raise ArgumentError.new(":token_provider returned a token with control characters")
        end
        "Bearer #{token}"
      end

      # Opt-in for sending credentials over plain http. Fails closed: only `true`,
      # or the strings "true", "1" and "yes", enable it. Any other value (including
      # "none", "disabled" or "false ") leaves it off.
      def self.insecure_allowed?(settings) : Bool
        case value = settings[:allow_insecure_auth]?
        when Bool   then value
        when String then {"true", "1", "yes"}.includes?(value.downcase)
        else             false
        end
      end

      # Effective scheme: Cloud IDs force https, otherwise :scheme, else https
      # when credentials are configured and http when they are not.
      def self.scheme(settings) : String
        return "https" if settings[:cloud_id]?
        if configured = settings[:scheme]?
          configured.to_s
        else
          credentials?(settings) ? "https" : "http"
        end
      end

      # Copy of the settings with credentials (:api_key, :bearer_token, :password,
      # :headers values, userinfo in :url and :proxy, and PEM text given as :client_cert or
      # :client_key) replaced, safe to print.
      def self.redact(settings)
        result = {} of Symbol => String
        settings.each do |key, value|
          result[key] = if REDACTED_KEYS.includes?(key)
                          "[REDACTED]"
                        elsif key == :token_provider
                          value.is_a?(Elasticsearch::TokenProvider) ? value.class.name : "[REDACTED]"
                        elsif key == :headers && value.is_a?(Hash)
                          # Header values may carry credentials (Authorization, Cookie, ...): keep names only.
                          "{" + value.keys.map { |name| "#{name.to_s.inspect} => \"[REDACTED]\"" }.join(", ") + "}"
                        elsif (key == :client_cert || key == :client_key) && pem_text?(value.to_s)
                          "[REDACTED]"
                        elsif key == :url || key == :proxy
                          redact_userinfo(value.to_s)
                        elsif key == :hosts
                          value.is_a?(Array) ? value.map { |url| redact_userinfo(url.to_s) }.to_s : redact_userinfo(value.to_s)
                        elsif value.is_a?(Elasticsearch::Instrumentation)
                          value.class.name
                        else
                          value.to_s
                        end
        end
        result
      end

      # The URL without its userinfo, which is all between the scheme and the last "@".
      private def self.redact_userinfo(url : String) : String
        url.sub(/\A([a-z][a-z0-9+.-]*:\/\/)?[\s\S]*@/i, "\\1[REDACTED]@")
      end

      # True when a setting that expects a file path holds PEM text instead.
      def self.pem_text?(value : String) : Bool
        value.includes?("-----BEGIN") || value.includes?('\n')
      end

      # Value for the Authorization header, or nil when no auth is configured or the
      # token comes from :token_provider, which is asked per request (see `bearer_header`).
      def self.authorization_header(settings) : String?
        validate!(settings)

        if api_key = settings[:api_key]?
          if api_key_id = settings[:api_key_id]?
            "ApiKey #{Base64.strict_encode("#{api_key_id}:#{api_key}")}"
          else
            "ApiKey #{api_key}"
          end
        elsif bearer = settings[:bearer_token]?
          "Bearer #{bearer}"
        end
      end

      # Decodes a Cloud ID into {host, port}, e.g. {"abc123.bar.cloud.es.io", 443}.
      # A port may follow either the host segment or the es_uuid segment.
      def self.parse_cloud_id(cloud_id : String) : {String, Int32}
        values = cloud_id.split(':')
        if values.size != 2 || values[1].empty?
          raise ArgumentError.new("Invalid :cloud_id, expected \"name:base64_data\"")
        end

        decoded = begin
          String.new(Base64.decode(values[1]))
        rescue Base64::Error
          raise ArgumentError.new("Invalid :cloud_id, data is not valid base64")
        end

        parts = decoded.split('$')
        if parts.size < 2 || parts[0].empty? || parts[1].empty?
          raise ArgumentError.new("Invalid :cloud_id, expected host$es_uuid in the decoded data")
        end

        host, _, host_port = parts[0].partition(':')
        uuid, _, uuid_port = parts[1].partition(':')

        unless host.matches?(/\A[A-Za-z0-9.-]+\z/) && uuid.matches?(/\A[A-Za-z0-9_-]+\z/)
          raise ArgumentError.new("Invalid :cloud_id, host or es_uuid contains invalid characters")
        end

        port = host_port.empty? ? uuid_port : host_port
        port_number = DEFAULT_CLOUD_PORT
        unless port.empty?
          port_number = port.to_i? || raise ArgumentError.new("Invalid :cloud_id, port is not a number")
          unless (1..65535).includes?(port_number)
            raise ArgumentError.new("Invalid :cloud_id, port #{port_number} is out of range")
          end
        end

        {"#{uuid}.#{host}", port_number}
      end

      # Base URL (scheme, host and port) for requests. Cloud IDs force https.
      def self.base_url(settings) : String
        if cloud_id = settings[:cloud_id]?
          host, port = parse_cloud_id(cloud_id.to_s)
          "https://#{host}:#{port}"
        else
          "#{scheme(settings)}://#{settings[:host]}:#{settings[:port]}"
        end
      end
    end
  end
end
