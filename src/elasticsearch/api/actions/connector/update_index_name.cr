module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the index name of a connector (Elasticsearch 8.13+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `index_name` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-index-name
        #
        def update_index_name(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_index_name")
        end
      end
    end
  end
end
