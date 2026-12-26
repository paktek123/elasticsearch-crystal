module Elasticsearch
  module API
    module Connector
      module Actions
        # Return a connector (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Boolean] :include_deleted Also return a soft-deleted connector (default: false, 9.0+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-connector-api.html
        #
        def get(arguments = {} of Symbol => String)
          valid_params = [:include_deleted]
          method = "GET"
          path = "_connector/#{connector_id(arguments)}"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
