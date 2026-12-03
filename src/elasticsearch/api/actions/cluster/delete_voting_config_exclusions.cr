module Elasticsearch
  module API
    module Cluster
      module Actions
        # Clears the voting configuration exclusion list.
        #
        # @example
        #
        #     client.cluster.delete_voting_config_exclusions({:wait_for_removal => "false"})
        #
        # @option arguments [Boolean] :wait_for_removal Wait for the excluded nodes to be removed from the cluster
        #                                               before clearing the list (default: true)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node (default: 30s)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/voting-config-exclusions.html
        #
        def delete_voting_config_exclusions(arguments = {} of Symbol => String)
          valid_params = [
            :wait_for_removal,
            :master_timeout,
          ]

          method = "DELETE"
          path = "_cluster/voting_config_exclusions"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
