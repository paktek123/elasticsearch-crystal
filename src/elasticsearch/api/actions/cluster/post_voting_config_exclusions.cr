module Elasticsearch
  module API
    module Cluster
      module Actions
        # Adds master-eligible nodes to the voting configuration exclusion list.
        #
        # Exactly one of `node_names` or `node_ids` must be given.
        #
        # @example
        #
        #     client.cluster.post_voting_config_exclusions({:node_names => "node-1", :timeout => "5s"})
        #
        # @option arguments [String] :node_names Comma-separated list of node names to exclude
        # @option arguments [String] :node_ids Comma-separated list of node IDs to exclude
        # @option arguments [Time] :timeout Explicit operation timeout (default: 30s)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node (default: 30s)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/voting-config-exclusions.html
        #
        def post_voting_config_exclusions(arguments = {} of Symbol => String)
          valid_params = [
            :node_names,
            :node_ids,
            :timeout,
            :master_timeout,
          ]

          if arguments[:node_names]? && arguments[:node_ids]?
            raise ArgumentError.new("Only one of 'node_names' or 'node_ids' may be specified")
          end
          unless arguments[:node_names]? || arguments[:node_ids]?
            raise ArgumentError.new("Required argument 'node_names' or 'node_ids' missing")
          end

          method = "POST"
          path = "_cluster/voting_config_exclusions"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
