module Elasticsearch
  module API
    module Connector
      module Actions
        # Activate the valid draft filtering of a connector (Elasticsearch 8.14+, experimental)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-active-filtering
        #
        def update_active_filtering(arguments = {} of Symbol => String)
          connector_put_field(arguments, "_filtering/_activate")
        end
      end
    end
  end
end
