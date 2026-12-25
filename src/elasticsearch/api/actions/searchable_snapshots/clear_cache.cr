module Elasticsearch
  module API
    module SearchableSnapshots
      module Actions
        # Clear the shared cache of partially mounted indices (experimental).
        #
        # @option arguments [String, Array] :index Indices, data streams or aliases (default: all)
        # @option arguments [String] :expand_wildcards Expand wildcards to open, closed, hidden, none or all
        # @option arguments [Boolean] :allow_no_indices Whether to allow expressions that resolve to no indices
        # @option arguments [Boolean] :ignore_unavailable Whether to ignore missing or closed indices
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-searchable-snapshots-clear-cache
        #
        def clear_cache(arguments = {} of Symbol => String)
          valid_params = [
            :allow_no_indices,
            :expand_wildcards,
            :ignore_unavailable,
          ]

          index = arguments.has_key?(:index) ? Utils.__name_list(arguments[:index], "index") : ""

          method = "POST"
          path = Utils.__pathify index, "_searchable_snapshots/cache/clear"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
