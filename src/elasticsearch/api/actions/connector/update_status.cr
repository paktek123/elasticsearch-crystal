module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the status of a connector (Elasticsearch 8.13+, experimental)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `status` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-status
        #
        def update_status(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_status")
        end
      end
    end
  end
end
