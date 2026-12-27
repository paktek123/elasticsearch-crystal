module Elasticsearch
  module API
    module Actions
      # Execute several search template requests within the same API call.
      #
      # The body is a list of header/body pairs, serialised as NDJSON and sent with
      # `Content-Type: application/x-ndjson`. Items which are Strings are sent as is.
      #
      # @example
      #
      #     client.msearch_template({:index => "test_index", :body => [
      #       {} of String => String, {"id" => "my_template", "params" => {"q" => "foo"}},
      #       {} of String => String, {"source" => {"query" => {"match" => {"title" => "{{q}}"}}}, "params" => {"q" => "bar"}}
      #     ]})
      #
      # @option arguments [List] :index A comma-separated list of index names to use as default
      # @option arguments [Array] :body The request definitions (header and body pairs) (*Required*)
      # @option arguments [String] :search_type Search operation type (options: query_then_fetch, dfs_query_then_fetch)
      # @option arguments [Number] :max_concurrent_searches Controls the maximum number of concurrent searches the multi search api will execute
      # @option arguments [Boolean] :typed_keys Specify whether aggregation and suggester names should be prefixed by their respective types in the response
      # @option arguments [Boolean] :rest_total_hits_as_int Indicates whether hits.total should be rendered as an integer or an object
      # @option arguments [Boolean] :ccs_minimize_roundtrips Indicates whether network round-trips should be minimized as part of cross-cluster search requests execution
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/multi-search-template.html
      #
      def msearch_template(arguments = {} of Symbol => String)
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        arguments = arguments.clone
        index = arguments.delete(:index) || ""

        Utils.__ignore_type(arguments)

        valid_params = [
          :search_type,
          :max_concurrent_searches,
          :typed_keys,
          :rest_total_hits_as_int,
          :ccs_minimize_roundtrips,
        ]

        method = "POST"
        path = Utils.__pathify Utils.__listify(Utils.__list_names(index, "index")), "_msearch/template"

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = case payload = arguments[:body]
               when String, Array then Utils.__ndjson(payload)
               else                    raise ArgumentError.new("msearch_template :body must be an Array or an NDJSON String, got #{payload.class}")
               end

        perform_request(method, path, params, body, headers: {"Content-Type" => "application/x-ndjson"}).body
      end
    end
  end
end
