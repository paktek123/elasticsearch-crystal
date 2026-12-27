module Elasticsearch
  module API
    module Indices
      module Actions
        # "Flush" the index or indices.
        #
        # The "flush" operation clears the transaction log and memory and writes data to disk.
        # It corresponds to a Lucene "commit" operation.
        #
        # @note The flush operation is handled automatically by Elasticsearch, you don't need to perform it manually.
        #
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or empty string for all indices
        # @option arguments [Boolean] :force Whether a flush should be forced even if it is not necessarily needed ie.
        #                                    if no changes will be committed to the index. (Internal)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices. (This includes `_all` string or when no
        #                                               indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Boolean] :wait_if_ongoing Wait for a flush that is already running instead of failing
        #
        # Without `:index`, flushes all indices.
        #
        # @see http://www.elasticsearch.org/guide/reference/api/admin-indices-flush/
        #
        def flush(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :force,
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :wait_if_ongoing,
          ]

          method = "POST"
          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index]?, "index")), "_flush"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
