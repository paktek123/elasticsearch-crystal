module Elasticsearch
  module API
    module Connector
      module Actions
        # Create a connector, or replace the one with the same id (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID; Elasticsearch generates one when omitted
        # @option arguments [Hash] :body Optional connector document: `description`, `index_name`, `is_native`, `language`, `name`, `service_type`
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/create-connector-api.html
        #
        def put(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "PUT"
          path = "_connector"
          path = "#{path}/#{connector_id(arguments)}" unless arguments[:connector_id]?.nil?
          params = Utils.__validate_and_extract_params arguments.reject(:connector_id), valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
