module Elasticsearch
  module API
    module Esql
      module Actions
        # Run an ES|QL query asynchronously (ES 8.13+). The response holds an `id` (if the query
        # is still running, or `keep_on_completion` is true) to use with `async_query_get`,
        # `async_query_stop` and `async_query_delete`.
        #
        # @example
        #
        #     client.esql.async_query({:wait_for_completion_timeout => "0s", :keep_on_completion => true,
        #                              :body => {"query" => "FROM idx | LIMIT 10"}})
        #
        # @option arguments [Hash] :body The request body (required unless `:query` is given). Takes the same fields as `query`.
        # @option arguments [Elasticsearch::ESQL::Query, String] :query Added to the body as `query`
        # @option arguments [String] :format Response format: json (default), csv, tsv, txt
        # @option arguments [String] :delimiter Separator for csv responses (single character)
        # @option arguments [Boolean] :drop_null_columns Drop columns that are entirely null
        # @option arguments [Boolean] :allow_partial_results Return partial results on shard failures (8.19 / 9.x)
        # @option arguments [Time] :wait_for_completion_timeout How long to wait for results (default: 1s)
        # @option arguments [Time] :keep_alive How long the query and its results are stored (default: 5d)
        # @option arguments [Boolean] :keep_on_completion Store results even if the query completes in time
        #
        # Elasticsearch reads `wait_for_completion_timeout`, `keep_alive` and `keep_on_completion`
        # from the request body, so these arguments are added to it (overriding the same body keys).
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-async-query-api.html
        #
        def async_query(arguments = {} of Symbol => String)
          valid_params = [
            :format,
            :delimiter,
            :drop_null_columns,
            :allow_partial_results,
          ]
          method = "POST"
          path = "_query/async"

          arguments = arguments.clone
          body = Esql.body_with_query(arguments.delete(:body), arguments.delete(:query))
          raise ArgumentError.new("Required argument 'body' missing") if body.nil?

          options = {} of String => JSON::Any
          {:wait_for_completion_timeout, :keep_alive, :keep_on_completion}.each do |key|
            next unless arguments.has_key?(key)
            options[key.to_s] = JSON.parse(arguments.delete(key).to_json)
          end

          params = Utils.__validate_and_extract_params arguments, valid_params

          unless options.empty?
            hash = Esql.body_fields(body)
            raise ArgumentError.new("Argument 'body' must be a Hash") if hash.nil?
            options.each { |key, value| hash[key] = Esql::RawJSON.new(value.to_json) }
            body = hash
          end

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
