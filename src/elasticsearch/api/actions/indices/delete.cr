module Elasticsearch
  module API
    module Indices
      module Actions
        # Delete an index, list of indices, or all indices in the cluster.
        #
        # @example Delete an index
        #
        #     client.indices.delete index: 'foo'
        #
        # @example Delete a list of indices
        #
        #     client.indices.delete index: ['foo', 'bar']
        #     client.indices.delete index: 'foo,bar'
        #
        #
        # @example Delete a list of indices matching wildcard expression
        #
        #     client.indices.delete index: 'foo*'
        #
        # @example Delete all indices
        #
        #     client.indices.delete index: '_all'
        #
        # @option arguments [List] :index A comma-separated list of indices to delete;
        #                                 use `_all` to delete all indices
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        # @option arguments [Boolean] :allow_no_indices Whether to ignore wildcard expressions that resolve to no indices
        # @option arguments [String] :expand_wildcards Which kind of indices wildcard expressions expand to
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore missing or closed indices
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-delete-index/
        #
        def delete(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index)
          arguments = arguments.dup

          valid_params = [
            :timeout,
            :master_timeout,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]

          method = "DELETE"
          path = Utils.__pathify Utils.__listify(arguments[:index])

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
