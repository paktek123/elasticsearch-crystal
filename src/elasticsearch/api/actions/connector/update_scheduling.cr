module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the sync schedule of a connector (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `scheduling` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-scheduling
        #
        def update_scheduling(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_scheduling")
        end
      end
    end
  end
end
