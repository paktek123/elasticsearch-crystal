module Elasticsearch
  module API
    module Fleet
      module Actions
        # Run a search once the given checkpoints are visible for search
        # (Elasticsearch 7.16+, experimental).
        #
        # @example
        #
        #     client.fleet.search({:index => "my-index", :wait_for_checkpoints => [10],
        #                          :body => {"query" => {"match_all" => {} of String => String}}})
        #
        # @option arguments [String] :index A single index, or an alias of a single index (*Required*)
        # @option arguments [Hash] :body The search definition using the Query DSL
        # @option arguments [String|Array] :wait_for_checkpoints Checkpoints, one per shard, to wait for
        # @option arguments [String] :wait_for_checkpoints_timeout How long to wait for the checkpoints
        # @option arguments [Boolean] :allow_partial_search_results Whether to return partial results on failures
        #
        # The other URL parameters of the search API, such as `:q`, `:size` and `:sort`, are accepted too.
        #
        def search(arguments = {} of Symbol => String)
          arguments = arguments.dup
          index = Utils.__single_name(arguments.delete(:index), "index")
          body = arguments.delete(:body)

          valid_params = [
            :allow_no_indices,
            :allow_partial_search_results,
            :analyzer,
            :analyze_wildcard,
            :batched_reduce_size,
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
            :pre_filter_shard_size,
            :preference,
            :q,
            :request_cache,
            :rest_total_hits_as_int,
            :routing,
            :scroll,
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
            :version,
            :wait_for_checkpoints,
            :wait_for_checkpoints_timeout,
          ]
          params = {} of Symbol => String
          Utils.__validate_and_extract_params(arguments, valid_params).each do |k, v|
            params[k] = v.is_a?(Array) ? v.join(",") : v.to_s
          end

          path = Utils.__pathify(index, "_fleet", "_fleet_search")
          perform_request(body.nil? ? "GET" : "POST", path, params, body).body
        end
      end
    end
  end
end
