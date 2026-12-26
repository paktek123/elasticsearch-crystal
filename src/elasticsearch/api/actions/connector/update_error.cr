module Elasticsearch
  module API
    module Connector
      module Actions
        # Set or clear the error of a connector (Elasticsearch 8.12+, experimental)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `error`: a message, or `nil` to clear it (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-error
        #
        def update_error(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_error")
        end
      end
    end
  end
end
