module Elasticsearch
  module API
    module Indices
      module Actions
        # Return information about segments for one or more indices.
        #
        # The response contains information about segment size, number of documents, deleted documents, etc.
        # See also {Indices::Actions#forcemerge}.
        #
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or empty string
        #                                 to perform the operation on all indices
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression
        #                                               resolves into no concrete indices. (This includes `_all`
        #                                               string or when no indices have been specified)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices
        #                                              that are open, closed or both. (options: open, closed)
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Boolean] :verbose Whether to include detailed memory usage by Lucene (default: false) (8.x only, deprecated, no effect)
        # @option arguments [Boolean] :include_auto_calibration Include auto-calibration information (9.6+ only)
        # @option arguments [Boolean] :vector_formats Include the vector formats used by each segment's fields (8.15+)
        #
        # Without `:index`, returns the segments of all indices.
        #
        # @see http://elasticsearch.org/guide/reference/api/admin-indices-segments/
        #
        def segments(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :verbose,
            :include_auto_calibration,
            :vector_formats,
          ]

          method = "GET"
          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index]?, "index")), "_segments"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
