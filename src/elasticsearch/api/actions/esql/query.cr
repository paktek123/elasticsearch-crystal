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
        # @option arguments [Hash] :body The request body (required). Fields: `query` (required), `params`,
        #                                `filter`, `columnar`, `locale`, `include_ccs_metadata`
        # @option arguments [String] :format Response format: json (default), csv, tsv, txt (arrow is not supported)
        # @option arguments [String] :delimiter Separator for csv responses (single character)
        # @option arguments [Boolean] :drop_null_columns Drop columns that are entirely null
        #
        # Returns a `JSON::Any` for JSON responses and a raw `String` for csv/tsv/txt.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-query-api.html
        #
        def query(arguments={} of Symbol => String)
          valid_params = [
            :format,
            :delimiter,
            :drop_null_columns ]

          arguments = arguments.clone

          body = arguments.delete(:body)
          raise ArgumentError.new("Required argument 'body' missing") if body.nil?

          params = Utils.__validate_and_extract_params arguments, valid_params

          query_string = HTTP::Params.encode(params.reject(:ignore).transform_keys(&.to_s).transform_values(&.to_s))
          path = "_query"
          path += "?#{query_string}" unless query_string.empty?

          # The shared transport does not send query parameters or a
          # Content-Type header on POST requests, both of which ES|QL needs,
          # so this action issues its own request.
          url = "http://#{@settings[:host]}:#{@settings[:port]}/#{path}"
          response = HTTP::Client.post(url, headers: HTTP::Headers{"Content-Type" => "application/json"}, body: body.to_json)

          if response.headers["Content-Type"]?.try(&.includes?("application/json"))
            JSON.parse(response.body)
          else
            response.body
          end
        end
      end
    end
  end
end
