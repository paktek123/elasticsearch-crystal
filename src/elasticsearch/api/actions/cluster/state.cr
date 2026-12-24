module Elasticsearch
  module API
    module Cluster
      module Actions
        # Get information about the cluster state (indices settings, allocations, etc)
        #
        # @example
        #
        #     client.cluster.state
        #
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or omit to
        #                                 perform the operation on all indices
        # @option arguments [List] :metric Limit the information returned to the specified metrics
        #                                 (options: _all, blocks, index_templates, metadata, nodes, routing_table,
        #                                  master_node, version)
        # @option arguments [Boolean] :allow_no_indices Whether a wildcard expression matching no indices is allowed
        # @option arguments [Number] :wait_for_metadata_version Wait for the metadata version to reach this value
        # @option arguments [Time] :wait_for_timeout How long to wait for `wait_for_metadata_version`
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        #                                    (default: false)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression for inidices
        #                                              (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        #
        # @see http://elasticsearch.org/guide/reference/api/admin-cluster-state/
        #
        def state(arguments = {} of Symbol => String)
          arguments = arguments.dup
          index = Utils.__listify(arguments.delete(:index) || "")
          metric = Utils.__listify(arguments.delete(:metric) || "")
          # `index` is the second path segment, so it needs a metric in front of it
          metric = "_all" if metric.empty? && !index.empty?

          valid_params = [
            :local,
            :master_timeout,
            :flat_settings,
            :expand_wildcards,
            :ignore_unavailable,
            :allow_no_indices,
            :wait_for_metadata_version,
            :wait_for_timeout,
          ]

          method = "GET"
          path = Utils.__pathify "_cluster/state", metric, index
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
