module Elasticsearch
  module API
    module Connector
      module Actions
        # Create a connector with a generated id (Elasticsearch 8.12+, beta)
        #
        # @option arguments [Hash] :body Optional connector document: `description`, `index_name`, `is_native`, `language`, `name`, `service_type`
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/create-connector-api.html
        #
        def post(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "POST"
          path = "_connector"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
