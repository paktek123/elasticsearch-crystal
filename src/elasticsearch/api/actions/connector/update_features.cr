module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the features of a connector (Elasticsearch 8.15+, experimental)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `features` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-features
        #
        def update_features(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_features")
        end
      end
    end
  end
end
