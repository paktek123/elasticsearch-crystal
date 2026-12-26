module Elasticsearch
  module API
    module Connector
      module Actions
        # Return the required connector id as an encoded path segment
        private def connector_id(arguments) : String
          value = arguments[:connector_id]?.to_s
          raise ArgumentError.new("Required argument 'connector_id' missing") if value.blank?
          Utils.__path_segment(value, "connector_id")
        end

        # PUT one of the `update_*` endpoints that requires a body
        private def connector_put_body(arguments, suffix : String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          connector_put_field(arguments, suffix)
        end

        private def connector_put_field(arguments, suffix : String)
          path = "_connector/#{connector_id(arguments)}/#{suffix}"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_id), [] of Symbol

          perform_request("PUT", path, params, arguments[:body]?).body
        end
      end

      # Client for the "connector" namespace (includes the {Connector::Actions} methods).
      # Elasticsearch 8.12+ and 9.x.
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/connector-apis.html
      class ConnectorClient < Common::Client
        include Connector::Actions
      end
    end
  end
end
