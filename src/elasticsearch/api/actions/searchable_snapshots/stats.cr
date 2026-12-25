module Elasticsearch
  module API
    module SearchableSnapshots
      module Actions
        # Return statistics about searchable snapshot indices.
        #
        # @option arguments [String, Array] :index Indices or data streams (default: all)
        # @option arguments [String] :level Aggregation level: cluster, indices (default) or shards
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-searchable-snapshots-stats
        #
        def stats(arguments = {} of Symbol => String)
          valid_params = [
            :level,
          ]

          index = arguments.has_key?(:index) ? Utils.__name_list(arguments[:index], "index") : ""

          method = "GET"
          path = Utils.__pathify index, "_searchable_snapshots/stats"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
