module Elasticsearch
  module API
    module Esql
      module Actions
        # Run a synchronous ES|QL query (ES 8.11+).
        #
        # @example Run a query and get the JSON response
        #
        #     client.esql.query({:body => {"query" => "FROM idx | LIMIT 10"}})
        #
        # @example Get CSV back as a raw String
        #
        #     client.esql.query({:format => "csv", :body => {"query" => "FROM idx | LIMIT 10"}})
        #
        # @example Run a built query, passing values as params
        #
        #     query = Elasticsearch::ESQL.from("idx").where("name == ?")
        #     client.esql.query({:query => query, :body => {"params" => ["a"]}})
        #
        # @option arguments [Elasticsearch::ESQL::Query, String] :query Added to the body as `query`
        # @option arguments [Hash] :body The request body (required unless `:query` is given, must be a Hash; it is serialised to JSON).
        #                                Fields: `query`, `params`, `filter`, `columnar`, `locale`,
        #                                `include_ccs_metadata`
        # @option arguments [String] :format Response format: json (default), csv, tsv, txt (arrow is not supported)
        # @option arguments [String] :delimiter Separator for csv responses (single character)
        # @option arguments [Boolean] :drop_null_columns Drop columns that are entirely null
        # @option arguments [Boolean] :allow_partial_results Return partial results on shard failures (8.19 / 9.x)
        #
        # Returns a `JSON::Any` for JSON responses and a raw `String` for csv/tsv/txt.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-query-api.html
        #
        def query(arguments = {} of Symbol => String)
          valid_params = [
            :format,
            :delimiter,
            :drop_null_columns,
            :allow_partial_results,
          ]
          method = "POST"
          path = "_query"

          arguments = arguments.clone
          body = Esql.body_with_query(arguments.delete(:body), arguments.delete(:query))
          raise ArgumentError.new("Required argument 'body' missing") if body.nil?

          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
