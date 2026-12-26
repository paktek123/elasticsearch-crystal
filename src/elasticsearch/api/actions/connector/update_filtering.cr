module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the draft filtering of a connector (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `rules`, `advanced_snippet` or `filtering` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-filtering
        #
        def update_filtering(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_filtering")
        end
      end
    end
  end
end
