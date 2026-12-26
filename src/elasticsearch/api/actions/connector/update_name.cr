module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the name and description of a connector (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body `name` and/or `description` (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-connector-update-name
        #
        def update_name(arguments = {} of Symbol => String)
          connector_put_body(arguments, "_name")
        end
      end
    end
  end
end
