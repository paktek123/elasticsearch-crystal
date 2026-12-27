module Elasticsearch
  module API
    module ML
      module Actions
        # Get machine learning memory usage of nodes. Elasticsearch 8.2+
        #
        # @option arguments [String, Array] :node_id Node IDs or filters (optional; omit for all)
        # @option arguments [Time] :master_timeout Time to wait for the master node
        # @option arguments [Time] :timeout Time to wait for a response
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_memory_stats(arguments = {} of Symbol => String)
          node_id = arguments[:node_id]?.try { |id| Utils.__name_list(id, "node_id") } || ""
          valid_params = [:master_timeout, :timeout, :node_id]
          method = "GET"
          path = Utils.__pathify "_ml/memory", node_id, "_stats"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:node_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
