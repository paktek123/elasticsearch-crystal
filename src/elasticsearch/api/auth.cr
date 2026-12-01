require "base64"

module Elasticsearch
  module API
    # Authentication helpers: API key, bearer token and Elastic Cloud ID.
    #
    # Supported settings:
    #   :api_key       - encoded API key string, or the secret when :api_key_id is also given
    #   :api_key_id    - API key id; the client base64-encodes "id:api_key"
    #   :bearer_token  - service account / OAuth token
    #   :cloud_id      - "name:base64(host[:port]$es_uuid$kibana_uuid)", always uses https
    module Auth
      DEFAULT_CLOUD_PORT = 443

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

        if settings[:cloud_id]? && settings[:host]?
          raise ArgumentError.new("Only one of :cloud_id or :host can be set, not both")
        end

        if settings[:cloud_id]?
          parse_cloud_id(settings[:cloud_id].to_s)
        end
      end

      # Value for the Authorization header, or nil when no auth is configured.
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
      def self.parse_cloud_id(cloud_id : String) : {String, Int32}
        values = cloud_id.split(':')
        if values.size != 2 || values[1].empty?
          raise ArgumentError.new("Invalid :cloud_id #{cloud_id.inspect}, expected \"name:base64_data\"")
        end

        decoded = begin
          String.new(Base64.decode(values[1]))
        rescue Base64::Error
          raise ArgumentError.new("Invalid :cloud_id #{cloud_id.inspect}, data is not valid base64")
        end

        parts = decoded.split('$')
        if parts.size < 2 || parts[0].empty? || parts[1].empty?
          raise ArgumentError.new("Invalid :cloud_id #{cloud_id.inspect}, expected host$es_uuid in the decoded data")
        end

        host, _, port = parts[0].partition(':')
        port_number = DEFAULT_CLOUD_PORT
        unless port.empty?
          port_number = port.to_i? || raise ArgumentError.new("Invalid :cloud_id #{cloud_id.inspect}, port #{port.inspect} is not a number")
        end

        {"#{parts[1]}.#{host}", port_number}
      end

      # Base URL (scheme, host and port) for requests. Cloud IDs force https.
      def self.base_url(settings) : String
        if cloud_id = settings[:cloud_id]?
          host, port = parse_cloud_id(cloud_id.to_s)
          "https://#{host}:#{port}"
        else
          "http://#{settings[:host]}:#{settings[:port]}"
        end
      end
    end
  end
end
