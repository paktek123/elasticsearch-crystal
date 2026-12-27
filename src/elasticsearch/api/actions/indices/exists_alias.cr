module Elasticsearch
  module API
    module Indices
      module Actions
        # Return true if the specified alias exists, false otherwise.
        #
        # @example Check whether index alias named _myalias_ exists
        #
        #     client.indices.exists_alias? name: 'myalias'
        #
        # @option arguments [List] :index A comma-separated list of index names to filter aliases
        # @option arguments [List] :name A comma-separated list of alias names to return
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices. (This includes `_all` string or when no
        #                                               indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Boolean] :local Return local information, do not retrieve the state from master node
        #                                    (default: false) (8.x only)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node (9.x only)
        #
        # Without `:index`, checks all indices for the alias.
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-aliases/
        #
        def exists_alias(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :local,
            :master_timeout,
          ]

          method = "HEAD"
          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index]?, "index")), "_alias", Utils.__escape(arguments[:name].as(String))

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          begin
            perform_request(method, path, params, body).status == 200
          rescue Elasticsearch::NotFoundError
            false
          end
        end
      end
    end
  end
end
