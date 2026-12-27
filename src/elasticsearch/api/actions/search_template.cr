module Elasticsearch
  module API
    module Actions
      # Execute a search request using a search template (inline source or stored by id).
      #
      # @example
      #
      #     client.search_template({:index => "test_index", :body => {
      #       "source" => {"query" => {"match" => {"title" => "{{q}}"}}},
      #       "params" => {"q" => "foo"}
      #     }})
      #
      # @option arguments [List] :index A comma-separated list of index names to search; use `_all` or empty string to perform the operation on all indices
      # @option arguments [Hash] :body The search definition template and its params (*Required*)
      # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable (missing or closed)
      # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into no concrete indices
      # @option arguments [Boolean] :ignore_throttled Whether throttled indices are ignored (deprecated since 7.16)
      # @option arguments [String] :expand_wildcards Whether to expand wildcard expression to concrete indices that are open, closed or both
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      # @option arguments [List] :routing A comma-separated list of specific routing values
      # @option arguments [String] :scroll Specify how long a consistent view of the index should be maintained for scrolled search
      # @option arguments [String] :search_type Search operation type (options: query_then_fetch, dfs_query_then_fetch)
      # @option arguments [Boolean] :explain Specify whether to return detailed information about score computation as part of a hit
      # @option arguments [Boolean] :profile Specify whether to profile the query execution
      # @option arguments [Boolean] :typed_keys Specify whether aggregation and suggester names should be prefixed by their respective types in the response
      # @option arguments [Boolean] :rest_total_hits_as_int Indicates whether hits.total should be rendered as an integer or an object
      # @option arguments [Boolean] :ccs_minimize_roundtrips Indicates whether network round-trips should be minimized
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-template.html
      #
      def search_template(arguments = {} of Symbol => String)
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        arguments = arguments.clone
        index = arguments.delete(:index) || ""

        Utils.__ignore_type(arguments)

        valid_params = [
          :ignore_unavailable,
          :ignore_throttled,
          :allow_no_indices,
          :expand_wildcards,
          :preference,
          :routing,
          :scroll,
          :search_type,
          :explain,
          :profile,
          :typed_keys,
          :rest_total_hits_as_int,
          :ccs_minimize_roundtrips,
        ]

        method = "POST"
        path = Utils.__pathify Utils.__listify(Utils.__list_names(index, "index")), "_search", "template"

        params = Utils.__validate_and_extract_params arguments, valid_params
        body = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
