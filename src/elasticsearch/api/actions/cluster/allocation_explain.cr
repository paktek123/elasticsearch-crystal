module Elasticsearch
  module API
    module Cluster
      module Actions
        # Return the information about why a shard is or isn't allocated
        #
        # @option arguments [Hash] :body The index, shard, and primary flag to explain. Empty means 'explain the first unassigned shard'
        # @option arguments [Boolean] :include_yes_decisions Return 'YES' decisions in explanation (default: false)
        # @option arguments [Boolean] :include_disk_info Return information about disk usage and shard sizes
        #                                                (default: false)
        # @option arguments [String] :index Index of the shard to explain
        # @option arguments [Number] :shard Shard number to explain
        # @option arguments [Boolean] :primary Whether to explain the primary shard
        # @option arguments [String] :current_node Node currently holding the shard
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/cluster-allocation-explain.html
        #
        def allocation_explain(arguments = {} of Symbol => String)
          valid_params = [
            :include_yes_decisions,
            :include_disk_info,
            :current_node,
            :index,
            :primary,
            :shard,
            :master_timeout,
          ]
          method = "GET"
          path = "_cluster/allocation/explain"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
