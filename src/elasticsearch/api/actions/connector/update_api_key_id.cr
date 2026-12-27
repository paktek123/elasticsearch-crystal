module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the API key of a connector (Elasticsearch 8.13+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `api_key_id` and/or `api_key_secret_id` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-api-key-id
        #
        def update_api_key_id(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_api_key_id")
        end
      end
    end
  end
end
