module Elasticsearch
  module API
    module Indices
      module Actions
        # Validate a query
        #
        # @example Validate a simple query string query
        #
        #     client.indices.validate_query index: 'myindex', q: 'title:foo AND body:bar'
        #
        # @example Validate an invalid query (with explanation)
        #
        #     client.indices.validate_query index: 'myindex', q: '[[[ BOOM! ]]]', explain: true
        #
        # @example Validate a DSL query (with explanation and rewrite). With rewrite set to true, the
        #                                explanation is more detailed showing the actual Lucene query that will
        #                                be executed.
        #
        #     client.indices.validate_query index: 'myindex',
        #                                   rewrite: true,
        #                                   explain: true,
        #                                   body: {
        #                                     filtered: {
        #                                       query: {
        #                                         match: {
        #                                           title: 'foo'
        #                                         }
        #                                       },
        #                                       filter: {
        #                                         range: {
        #                                           published_at: {
        #                                             from: '2013-06-01'
        #                                           }
        #                                         }
        #                                       }
        #                                     }
        #                                   }
        #
        # @option arguments [List] :index A comma-separated list of index names to restrict the operation;
        #                                 omit, or use `_all`, to perform the operation on all indices
        # @option arguments [List] :type A comma-separated list of document types to restrict the operation;
        #                                leave empty to perform the operation on all types
        # @option arguments [Hash] :body The query definition specified with the Query DSL
        # @option arguments [Boolean] :explain Return detailed information about the error
        # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored
        #                                                 when unavailable (missing or closed)
        # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression
        #                                               resolves into no concrete indices.
        # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices
        #                                              that are open, closed or both.
        #                                              (options: open, closed, none, all)
        # @option arguments [String] :q Query in the Lucene query string syntax
        # @option arguments [String] :analyzer The analyzer to use for the query string
        # @option arguments [Boolean] :analyze_wildcard Specify whether wildcard and prefix queries should be
        #                                               analyzed (default: false)
        # @option arguments [String] :default_operator The default operator for query string query (AND or OR)
        #                                              (options: AND, OR)
        # @option arguments [String] :df The field to use as default where no field prefix is given in
        #                                the query string
        # @option arguments [Boolean] :lenient Specify whether format-based query failures (such as providing
        #                                      text to a numeric field) should be ignored
        # @option arguments [String] :_slice Slice identifier for sliced indices (9.5+, behind the `slice_indexing` feature flag)
        # @option arguments [Boolean] :all_shards Validate on all shards instead of one random shard per index
        # @option arguments [String] :routing Custom routing value (9.5+)
        #
        # @see http://www.elasticsearch.org/guide/reference/api/validate/
        #
        def validate_query(arguments = {} of Symbol => String)
          Utils.__check_optional_index(arguments)
          arguments = arguments.dup

          valid_params = [
            :rewrite,
            :explain,
            :ignore_unavailable,
            :allow_no_indices,
            :expand_wildcards,
            :q,
            :analyzer,
            :analyze_wildcard,
            :default_operator,
            :df,
            :lenient,
            :_slice,
            :all_shards,
            :routing,
          ]

          arguments = arguments.dup

          # :index is optional, except together with :type.
          index = arguments.has_key?(:type) ? arguments[:index] : arguments[:index]?

          if arguments.has_key? :body
            arg_body = arguments.delete(:body)
          else
            arg_body = nil
          end

          type = arguments.delete(:type) || ""

          method = "GET"
          path = Utils.__pathify Utils.__listify(index.as(String | Nil)),
            Utils.__listify(type),
            "_validate/query"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arg_body

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
