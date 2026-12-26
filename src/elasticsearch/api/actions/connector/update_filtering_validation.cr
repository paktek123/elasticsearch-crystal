module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the validation info of a connector's draft filtering (Elasticsearch 8.14+, experimental)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `validation`: `state` and `errors` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-filtering-validation
        #
        def update_filtering_validation(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_filtering/_validation")
        end
      end
    end
  end
end
