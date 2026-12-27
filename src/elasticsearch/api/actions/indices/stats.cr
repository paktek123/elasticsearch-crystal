module Elasticsearch
  module API
    module Indices
      module Actions
        # Return statistical information about one or more indices.
        #
        # The response contains comprehensive statistical information about metrics related to index:
        # how much time did indexing, search and other operations take, how much disk space it takes,
        # how much memory filter caches or field data require, etc.
        #
        # @example Get all available statistics for all indices
        #
        #     client.indices.stats
        #
        # @example Get statistics for a single index
        #
        #     client.indices.stats index: 'foo'
        #
        # @example Get statistics about documents and disk size for multiple indices
        #
        #     client.indices.stats({:index => ["foo", "bar"], :metric => ["docs", "store"]})
        #
        # @example Get statistics about field data for specific fields
        #
        #     client.indices.stats({:index => "foo", :metric => "fielddata", :fields => "created_at,tags"})
        #
        # @example Get statistics about searches, with segmentation for different search groups
        #
        #     client.indices.stats({:index => "foo", :metric => "search", :groups => "groupA,groupB"})
        #
        # @option arguments [List] :index A comma-separated list of index names; use `_all` or empty string
        #                                 to perform the operation on all indices
        # @option arguments [String,Array] :metric Limit the information returned to these metrics: _all, bulk,
        #                                          completion, dense_vector, docs, fielddata, flush, get,
        #                                          indexing, mappings, merge, query_cache, recovery, refresh,
        #                                          request_cache, search, segments, shard_stats,
        #                                          sparse_vector, store, translog, warmer
        # @option arguments [String] :fields A comma-separated list of fields for the `fielddata` and `completion`
        #                                    metrics (supports wildcards)
        # @option arguments [String] :completion_fields Like `:fields`, for the `completion` metric only
        # @option arguments [String] :fielddata_fields Like `:fields`, for the `fielddata` metric only
        # @option arguments [String] :groups A comma-separated list of search groups to include in the `search` statistics
        # @option arguments [String] :level Return stats aggregated at cluster, index or shard level
        #                                   (Options: cluster, indices, shards)
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that
        #                                              are open, closed or both. (options: open, closed)
        #
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into
        #                                               no concrete indices
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when
        #                                                 unavailable (missing, closed, etc)
        # @option arguments [Boolean] :include_segment_file_sizes Whether to report the aggregated disk usage of each one of the Lucene index files. Only applies if segment stats are requested. (default: false)
        # @option arguments [Boolean] :forbid_closed_indices Whether closed indices are excluded
        # @option arguments [Boolean] :include_auto_calibration Include auto-calibration information (9.6+ only)
        # @option arguments [Boolean] :include_unloaded_segments Include segments that are not loaded into memory
        #
        # Without `:index`, returns statistics for all indices.
        #
        # @see http://www.elasticsearch.org/guide/en/elasticsearch/reference/current/indices-stats.html
        #
        def stats(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :fields,
            :completion_fields,
            :fielddata_fields,
            :groups,
            :level,
            :expand_wildcards,
            :include_segment_file_sizes,
            :forbid_closed_indices,
            :include_auto_calibration,
            :include_unloaded_segments,
            # Not in the specification, but still read by the server.
            :allow_no_indices,
            :ignore_unavailable,
          ]

          arguments = arguments.dup
          # Only an absent :metric means all statistics; a blank one is an error.
          metric = arguments.has_key?(:metric) ? Utils.__name_list(arguments.delete(:metric), "metric") : ""

          method = "GET"

          path = Utils.__pathify Utils.__listify(Utils.__list_names(arguments[:index]?, "index")), "_stats", metric

          params = Utils.__validate_and_extract_params arguments, valid_params

          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
