module Elasticsearch
  module API
    module Shutdown
      module Actions
        # Remove a node's shutdown record so it can resume normal operations (Elasticsearch 7.13+)
        #
        # @option arguments [String] :node_id Node ID (*Required*)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/node-lifecycle-api.html
        #
        def delete_node(arguments = {} of Symbol => String)
          if !arguments.has_key?(:node_id)
            raise ArgumentError.new("Required argument 'node_id' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
          ]
          method = "DELETE"
          path = Utils.__pathify "_nodes", Utils.__path_segment(arguments[:node_id], "node_id"), "shutdown"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
