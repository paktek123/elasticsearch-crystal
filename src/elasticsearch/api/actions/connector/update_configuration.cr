module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the configuration of a connector (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `configuration` or `values` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-configuration
        #
        def update_configuration(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_configuration")
        end
      end
    end
  end
end
