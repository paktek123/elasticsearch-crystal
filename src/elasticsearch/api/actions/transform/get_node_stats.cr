module Elasticsearch
  module API
    module Transform
      module Actions
        # Get per-node transform scheduler statistics (Elasticsearch 8.15+)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-get-node-stats
        def get_node_stats(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

          method = "GET"
          path = "_transform/_node_stats"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
