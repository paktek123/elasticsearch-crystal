module Elasticsearch
  module API
    module SearchableSnapshots
      module Actions
        # Return statistics about the shared cache of partially mounted indices (experimental).
        #
        # @option arguments [String, Array] :node_id Node ids or names (default: all)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-searchable-snapshots-cache-stats
        #
        def cache_stats(arguments = {} of Symbol => String)
          node_id = arguments.has_key?(:node_id) ? Utils.__name_list(arguments[:node_id], "node_id") : ""

          method = "GET"
          path = Utils.__pathify "_searchable_snapshots", node_id, "cache/stats"
          params = Utils.__validate_and_extract_params arguments
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
