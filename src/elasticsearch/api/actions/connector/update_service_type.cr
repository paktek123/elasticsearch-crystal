module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the service type of a connector (Elasticsearch 8.13+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `service_type` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-service-type
        #
        def update_service_type(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_service_type")
        end
      end
    end
  end
end
