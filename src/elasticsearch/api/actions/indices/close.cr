module Elasticsearch
  module API
    module Indices
      module Actions
        # Close an index (keep the data on disk, but deny operations with the index).
        #
        # A closed index can be opened again with the {Indices::Actions#close} API.
        #
        # @example Close index named _myindex_
        #
        #     client.indices.close index: 'myindex'
        #
        # @option arguments [List] :index A comma separated list of indices to perform the operation on
        #                                 (*Required*)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices. (This includes `_all` string or when no
        #                                               indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        # @option arguments [Number | String] :wait_for_active_shards Number of active shard copies to wait for
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-open-close/
        #
        def close(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :index)
          if !arguments.has_key?(:index)
            raise ArgumentError.new("Required argument 'index' missing")
          end

          valid_params = [
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :timeout,
            :master_timeout,
            :wait_for_active_shards,
          ]

          method = "POST"
          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index], "index", required: true)), "_close"
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
