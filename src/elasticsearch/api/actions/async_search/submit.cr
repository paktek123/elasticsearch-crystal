module Elasticsearch
  module API
    module AsyncSearch
      module Actions
        # Run a search asynchronously. Returns an id that can be used with get, status and delete
        #
        # @option arguments [List] :index A comma-separated list of index names to search; use `_all`
        #                                 or leave empty to search all indices
        # @option arguments [Hash] :body The search definition using the Query DSL
        # @option arguments [Time] :wait_for_completion_timeout Blocks and waits for the search to complete up to
        #                                                       the timeout (default: 1s)
        # @option arguments [Boolean] :keep_on_completion Store the search and its results even if it completes
        #                                                 within wait_for_completion_timeout (default: false)
        # @option arguments [Time] :keep_alive How long the search and its results are stored (default: 5d)
        # @option arguments [Number] :batched_reduce_size Number of shard results reduced at once on the coordinating node
        # @option arguments [Boolean] :request_cache Specify if request cache should be used for this request
        #
        # Common search parameters (analyzer, q, size, sort, _source, ...) are also accepted.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/async-search.html
        #
        def submit(arguments = {} of Symbol => String)
          valid_params = [
            :wait_for_completion_timeout,
            :keep_on_completion,
            :keep_alive,
            :batched_reduce_size,
            :request_cache,
            :analyzer,
            :analyze_wildcard,
            :allow_no_indices,
            :allow_partial_search_results,
            :ccs_minimize_roundtrips,
            :default_operator,
            :df,
            :docvalue_fields,
            :expand_wildcards,
            :explain,
            :from,
            :ignore_throttled,
            :ignore_unavailable,
            :lenient,
            :max_concurrent_shard_requests,
            :min_compatible_shard_node,
            :preference,
            :q,
            :routing,
            :search_type,
            :seq_no_primary_term,
            :size,
            :sort,
            :_source,
            :_source_excludes,
            :_source_includes,
            :stats,
            :stored_fields,
            :suggest_field,
            :suggest_mode,
            :suggest_size,
            :suggest_text,
            :terminate_after,
            :timeout,
            :track_scores,
            :track_total_hits,
            :typed_keys,
            :rest_total_hits_as_int,
            :version,
          ]

          arguments = arguments.clone

          index = arguments.delete(:index) || ""

          method = "POST"
          path = Utils.__pathify(Utils.__listify(index.as(String)), "_async_search")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
