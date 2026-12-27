require "html"

module Elasticsearch
  module API
    module Actions
      # Return documents matching a query, as well as aggregations (facets), highlighted snippets, suggestions, etc.
      #
      # The search API is used to query one or more indices either using simple
      # [query string queries](http://www.elasticsearch.org/guide/reference/api/search/uri-request/)
      # as the `:q` argument , or by passing the
      # [full request definition](http://www.elasticsearch.org/guide/reference/api/search/request-body/)
      # in the [Query DSL](http://www.elasticsearch.org/guide/reference/query-dsl/) as the `:body` argument.
      #
      # @example Search with a simple query string query
      #
      #     client.search index: 'myindex', q: 'title:test'
      #
      # @example Passing a full request definition in the Elasticsearch's Query DSL as a `Hash`
      #
      #     client.search index: 'myindex',
      #                   body: {
      #                     query: { match: { title: 'test' } },
      #                     aggregations: { tags: { terms: { field: 'tags' } } }
      #                   }
      #
      # @example Paginating results: return 10 documents, beginning from the 10th
      #
      #     client.search index: 'myindex',
      #                   body: {
      #                     query: { match: { title: 'test' } },
      #                     from: 10,
      #                     size: 10
      #                   }
      #
      # @example Passing a request built with `Elasticsearch::DSL`
      #
      #     search = Elasticsearch::DSL::Search.new.query(Elasticsearch::DSL::Q.match("title", "test"))
      #     client.search({:index => "myindex", :body => search})
      #
      # @example Passing the search definition as a `String`, built with a JSON builder
      #
      #     require 'jbuilder'
      #
      #     json = Jbuilder.encode do |json|
      #       json.query do
      #         json.match do
      #           json.title do
      #             json.query    'test 1'
      #             json.operator 'and'
      #           end
      #         end
      #       end
      #     end
      #
      #     client.search index: 'myindex', body: json
      #
      # @example Wrapping the result in [`Hashie::Mash`](https://github.com/intridea/hashie) for easier access
      #
      #     response = client.search index: 'myindex',
      #                              body: {
      #                                query:  { match: { title: 'test' } },
      #                                aggregations: { tags:  { terms: { field: 'tags' } } }
      #                              }
      #
      #     response = Hashie::Mash.new response
      #
      #     response.hits.hits.first._source.title
      #
      #     response.aggregations.tags.terms.to_a.map { |f| "#{f.term} [#{f.count}]" }.join(', ')
      #
      # @option arguments [List] :index A comma-separated list of index names to search; use `_all`
      #                                 or empty string to perform the operation on all indices
      # @option arguments [List] :type Ignored: document types were removed in Elasticsearch 8
      #                                and are not sent in the request path or query string
      # @option arguments [Hash] :body The search definition using the Query DSL
      # @option arguments [String] :analyzer The analyzer to use for the query string
      # @option arguments [Boolean] :analyze_wildcard Specify whether wildcard and prefix queries should be analyzed
      #                                               (default: false)
      # @option arguments [String] :default_operator The default operator for query string query (AND or OR)
      #                                              (options: AND, OR)
      # @option arguments [String] :df The field to use as default where no field prefix is given in the query string
      # @option arguments [Boolean] :explain Specify whether to return detailed information about score computation
      #                                      as part of a hit
      # @option arguments [List] :docvalue_fields A comma-separated list of fields to return as the docvalue
      #                                           representation of a field for each hit
      # @option arguments [List] :stored_fields A comma-separated list of stored fields to return as part of a hit
      # @option arguments [Number] :from Starting offset (default: 0)
      # @option arguments [Boolean] :lenient Specify whether format-based query failures
      #                                      (such as providing text to a numeric field) should be ignored
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      #                                        (default: random)
      # @option arguments [String] :q Query in the Lucene query string syntax
      # @option arguments [Boolean] :request_cache Specify if request cache should be used for this request
      #                                            (defaults to index level setting)
      # @option arguments [List] :routing A comma-separated list of specific routing values
      # @option arguments [Duration] :scroll Specify how long a consistent view of the index should be maintained
      #                                      for scrolled search
      # @option arguments [String] :search_type Search operation type (options: query_then_fetch, query_and_fetch,
      #                                         dfs_query_then_fetch, dfs_query_and_fetch, count, scan)
      # @option arguments [Number] :size Number of hits to return (default: 10)
      # @option arguments [List] :sort A comma-separated list of <field>:<direction> pairs
      # @option arguments [String] :_source Specify whether the _source field should be returned,
      #                                     or a list of fields to return
      # @option arguments [List] :stored_fields A comma-separated list of stored fields to return in the response
      # @option arguments [List] :stats Specific 'tag' of the request for logging and statistical purposes
      # @option arguments [String] :suggest_field Specify which field to use for suggestions
      # @option arguments [String] :suggest_mode Specify suggest mode (options: missing, popular, always)
      # @option arguments [Number] :suggest_size How many suggestions to return in response
      # @option arguments [Text] :suggest_text The source text for which the suggestions should be returned
      # @option arguments [Number] :terminate_after The maximum number of documents to collect for each shard
      # @option arguments [Time] :timeout Explicit operation timeout
      # @option arguments [Boolean] :typed_keys Specify whether aggregation and suggester names should be prefixed by their respective types in the response
      # @option arguments [Boolean] :version Specify whether to return document version as part of a hit
      # @option arguments [Number] :batched_reduce_size The number of shard results that should be reduced at once on the coordinating node. This value should be used as a protection mechanism to reduce the memory overhead per search request if the potential number of shards in the request can be large.
      # @option arguments [List] :_source_excludes A list of fields to exclude from the returned _source field
      # @option arguments [List] :_source_includes A list of fields to extract and return from the _source field
      # @option arguments [Boolean] :_source_exclude_vectors Whether vectors are excluded from the returned _source (Elasticsearch 9.x only)
      # @option arguments [Boolean] :allow_partial_search_results Whether to return partial results on shard failures or timeouts
      # @option arguments [Boolean] :ccs_minimize_roundtrips Whether to minimize network round-trips in cross-cluster search
      # @option arguments [Boolean] :force_synthetic_source Whether to force synthetic _source
      # @option arguments [Boolean] :ignore_throttled Whether throttled indices are ignored
      # @option arguments [Boolean] :include_named_queries_score Whether to include the scores of named queries
      # @option arguments [Number] :max_concurrent_shard_requests Maximum concurrent shard requests per node
      # @option arguments [Number] :pre_filter_shard_size Shard count threshold for the pre-filter round-trip
      # @option arguments [Boolean] :rest_total_hits_as_int Whether to return hits.total as an integer
      # @option arguments [Boolean] :seq_no_primary_term Whether to return the sequence number and primary term of hits
      # @option arguments [Boolean] :track_scores Whether to calculate scores when not sorting on them
      # @option arguments [Boolean|Number] :track_total_hits Whether, or up to which count, to track the total number of hits
      #
      # @return [Hash]
      #
      # @see http://www.elasticsearch.org/guide/reference/api/search/
      # @see http://www.elasticsearch.org/guide/reference/api/search/request-body/
      #
      def search(arguments = {} of Symbol => String)
        __search_response(arguments).body
      end

      # Same as `search`, but returns the full `Response` (status, headers, body, warnings).
      def search_with_meta(arguments = {} of Symbol => String) : Common::Response
        __search_response(arguments)
      end

      private def __search_response(arguments) : Common::Response
        valid_params = [
          :analyzer,
          :analyze_wildcard,
          :default_operator,
          :df,
          :explain,
          :docvalue_fields,
          :stored_fields,
          :from,
          :ignore_unavailable,
          :allow_no_indices,
          :expand_wildcards,
          :lenient,
          :preference,
          :q,
          :request_cache,
          :routing,
          :scroll,
          :search_type,
          :size,
          :sort,
          :_source,
          :stats,
          :suggest_field,
          :suggest_mode,
          :suggest_size,
          :suggest_text,
          :terminate_after,
          :timeout,
          :typed_keys,
          :version,
          :batched_reduce_size,
          :_source_excludes,
          :_source_includes,
          :_source_exclude_vectors,
          :allow_partial_search_results,
          :ccs_minimize_roundtrips,
          :force_synthetic_source,
          :ignore_throttled,
          :include_named_queries_score,
          :max_concurrent_shard_requests,
          :pre_filter_shard_size,
          :rest_total_hits_as_int,
          :seq_no_primary_term,
          :track_scores,
          :track_total_hits,
        ]

        method = "GET"

        # Take the URL part and body out of the arguments so they are not sent as query
        # parameters, working on a copy so that the caller's Hash stays as it was
        arguments = arguments.dup
        body = arguments.delete(:body)
        index = arguments.delete(:index)
        arguments.delete(:type)

        # A search with a point in time (`pit` in the body) must not name an index:
        # the PIT already identifies the indices, so the path is just `/_search`.
        if index.nil?
          pit_in_body = (body.is_a?(Hash) && (body.has_key?("pit") || body.has_key?(:pit))) ||
                        (body.is_a?(String) && body.includes?("\"pit\""))
          index = pit_in_body ? "" : "_all"
        end

        # `:q` is a query-string parameter, not a path segment.
        path = Utils.__pathify(Utils.__listify(index.is_a?(Array) ? Utils.__list_names(index, "index") : index.to_s), "_search")

        extracted = Utils.__validate_and_extract_params arguments, valid_params

        # Normalize values (lists become comma-separated; booleans stay as they are)
        params = {} of Symbol => String | Bool
        extracted.each do |k, v|
          params[k] = case v
                      when Array then v.map(&.to_s).join(",")
                      when Bool  then v
                      else            v.to_s
                      end
        end

        # FIX: Unescape the `filter_path` parameter due to __listify default behavior. Investigate.
        params[:filter_path] = HTML.unescape(params[:filter_path].to_s) if params.has_key?(:filter_path)

        perform_request(method, path, params, body)
      end
    end
  end
end
