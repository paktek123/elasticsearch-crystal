module Elasticsearch
  module API
    module Shutdown
      module Actions
        # Prepare a node to be shut down, or change the type of a pending shutdown
        # (Elasticsearch 7.13+). This does not stop the Elasticsearch process.
        #
        # Meant for Elastic's orchestration products; operator privileges may be required.
        #
        # @option arguments [String] :node_id Node ID (*Required*). It is not checked against the cluster's nodes,
        #                                     so node names and `_local` are not resolved.
        # @option arguments [Hash] :body `type` (`restart`, `remove` or `replace`) and `reason`, plus
        #                                `allocation_delay` (restart) or `target_node_name` (replace) (*Required*)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/node-lifecycle-api.html
        #
        def put_node(arguments = {} of Symbol => String)
          if !arguments.has_key?(:node_id)
            raise ArgumentError.new("Required argument 'node_id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
          ]
          method = "PUT"
          path = Utils.__pathify "_nodes", Utils.__path_segment(arguments[:node_id], "node_id"), "shutdown"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
