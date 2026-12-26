module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the `is_native` flag of a connector (Elasticsearch 8.13+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `is_native` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-native
        #
        def update_native(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_native")
        end
      end
    end
  end
end
