module Elasticsearch
  module API
    module Shutdown
      module Actions
        # Return the shutdown status of nodes (Elasticsearch 7.13+)
        #
        # @option arguments [String, Array] :node_id Node IDs, comma-separated or as an Array (default: all
        #                                            nodes with a shutdown record)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/node-lifecycle-api.html
        #
        def get_node(arguments = {} of Symbol => String)
          valid_params = [
            :master_timeout,
          ]
          method = "GET"
          node_id = arguments[:node_id]?
          node_id = Utils.__name_list(node_id, "node_id") if node_id
          path = Utils.__pathify "_nodes", node_id || "", "shutdown"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
