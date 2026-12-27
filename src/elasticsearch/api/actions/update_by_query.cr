module Elasticsearch
  module API
    module Actions
      # Process every document matching a query, potentially updating it
      #
      # @example Update all documents in the index, eg. to pick up new mappings
      #
      #     client.update_by_query index: 'articles'
      #
      # @example Update a property of documents matching a query in the index
      #
      #     client.update_by_query index: 'article',
      #                            body: {
      #                              script: { inline: 'ctx._source.views += 1' },
      #                              query: { match: { title: 'foo' } }
      #                            }
      #
      # @option arguments [List] :index A comma-separated list of index names to search; use `_all` or empty string to perform the operation on all indices (*Required*)
      # @option arguments [List] :type A comma-separated list of document types to search; leave empty to perform the operation on all types
      # @option arguments [Hash] :body The search definition using the Query DSL
      # @option arguments [String] :analyzer The analyzer to use for the query string
      # @option arguments [Boolean] :analyze_wildcard Specify whether wildcard and prefix queries should be analyzed (default: false)
      # @option arguments [String] :default_operator The default operator for query string query (AND or OR) (options: AND, OR)
      # @option arguments [String] :df The field to use as default where no field prefix is given in the query string
      # @option arguments [Number] :from Starting offset (default: 0)
      # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable (missing or closed)
      # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into no concrete indices. (This includes `_all` string or when no indices have been specified)
      # @option arguments [String] :conflicts What to do when the reindex hits version conflicts? (options: abort, proceed)
      # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that are open, closed or both. (options: open, closed, none, all)
      # @option arguments [Boolean] :lenient Specify whether format-based query failures (such as providing text to a numeric field) should be ignored
      # @option arguments [String] :pipeline Ingest pipeline to set on index requests made by this action. (default: none)
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on (default: random)
      # @option arguments [String] :q Query in the Lucene query string syntax
      # @option arguments [List] :routing A comma-separated list of specific routing values
      # @option arguments [Duration] :scroll Specify how long a consistent view of the index should be maintained for scrolled search
      # @option arguments [String] :search_type Search operation type (options: query_then_fetch, dfs_query_then_fetch)
      # @option arguments [Time] :search_timeout Explicit timeout for each search request. Defaults to no timeout.
      # @option arguments [List] :sort A comma-separated list of <field>:<direction> pairs
      # @option arguments [Number] :terminate_after The maximum number of documents to collect for each shard, upon reaching which the query execution will terminate early.
      # @option arguments [List] :stats Specific 'tag' of the request for logging and statistical purposes
      # @option arguments [Time] :timeout Time each individual bulk request should wait for shards that are unavailable.
      # @option arguments [Boolean] :version Specify whether to return document version as part of a hit
      # @option arguments [Boolean] :version_type Should the document increment the version number (internal) on hit or not (reindex)
      # @option arguments [Boolean] :request_cache Specify if request cache should be used for this request or not, defaults to index level setting
      # @option arguments [Boolean] :refresh Should the effected indexes be refreshed?
      # @option arguments [Integer] :scroll_size Size on the scroll request powering the update_by_query
      # @option arguments [Boolean] :wait_for_completion Should the request should block until the reindex is complete.
      # @option arguments [Float] :requests_per_second The throttle for this request in sub-requests per second. 0 means set no throttle.
      # @option arguments [Number] :max_docs Maximum number of documents to process
      # @option arguments [Number|String] :slices Number of slices the task is divided into, or `auto`
      # @option arguments [Number|String] :wait_for_active_shards Number of shard copies that must be active before proceeding
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/master/docs-update-by-query.html
      #
      def update_by_query(arguments = {} of Symbol => String)
        Utils.__check_path_arguments(arguments, :index)
        if !arguments.has_key?(:index)
          raise ArgumentError.new("Required argument 'index' missing")
        end

        valid_params = [
          :analyzer,
          :analyze_wildcard,
          :default_operator,
          :df,
          :from,
          :ignore_unavailable,
          :allow_no_indices,
          :conflicts,
          :expand_wildcards,
          :lenient,
          :pipeline,
          :preference,
          :q,
          :routing,
          :scroll,
          :search_type,
          :search_timeout,
          :sort,
          :terminate_after,
          :stats,
          :timeout,
          :version,
          :version_type,
          :request_cache,
          :refresh,
          :scroll_size,
          :wait_for_completion,
          :requests_per_second,
          :max_docs,
          :slices,
          :wait_for_active_shards,
        ]

        method = "POST"

        if arguments.has_key? :type
          type = arguments[:type]
        else
          type = ""
        end

        if arguments.has_key? :body
          body = arguments[:body]
        else
          body = nil
        end

        path = Utils.__pathify Utils.__listify(arguments[:index].as(String)),
          Utils.__listify(type),
          "/_update_by_query"

        params = Utils.__validate_and_extract_params arguments, valid_params

        perform_request(method, path, params, body).body
      end
    end
  end
end
