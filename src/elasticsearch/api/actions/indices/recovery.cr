module Elasticsearch
  module API
    module Indices
      module Actions
        # Return information about shard recovery for one or more indices
        #
        # @example Get recovery information for a single index
        #
        #     client.indices.recovery index: 'foo'
        #
        # @example Get detailed recovery information for multiple indices
        #
        #     client.indices.recovery index: ['foo', 'bar'], detailed: true
        #
        # @example Get recovery information for all indices
        #
        #     client.indices.recovery
        #
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or empty string to perform the operation on all indices
        # @option arguments [Boolean] :detailed Whether to display detailed information about shard recovery
        # @option arguments [Boolean] :active_only Display only those recoveries that are currently on-going
        # @option arguments [Boolean] :human Whether to return time and byte values in human readable format
        # @option arguments [Boolean] :allow_no_indices Whether to ignore wildcard expressions that resolve to no indices
        # @option arguments [String] :expand_wildcards Which kind of indices wildcard expressions expand to
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore missing or closed indices
        #
        # Without `:index`, returns recovery information for all indices.
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/master/indices-recovery.html
        #
        def recovery(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :detailed,
            :active_only,
            :human,
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]
          method = "GET"
          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index]?, "index")), "_recovery"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
