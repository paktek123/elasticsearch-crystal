module Elasticsearch
  module API
    module Actions
      # Return the capabilities of fields across one or more indices.
      #
      # @example Capabilities of all fields in an index
      #
      #     client.field_caps({:index => "myindex", :fields => "*"})
      #
      # @example Restrict to some fields, with an index filter in the body
      #
      #     client.field_caps({:index => "myindex", :fields => ["title", "tags"],
      #                        :body => {"index_filter" => {"term" => {"tags" => "a"}}}})
      #
      # @option arguments [List] :index A comma-separated list of indices (default: all)
      # @option arguments [List] :fields Comma-separated list of fields to retrieve capabilities for (supports wildcards)
      # @option arguments [Boolean] :allow_no_indices Whether to ignore if a wildcard indices expression resolves into no concrete indices
      # @option arguments [String] :expand_wildcards Type of index that wildcard patterns can match (open, closed, hidden, none, all)
      # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable
      # @option arguments [Boolean] :include_unmapped Whether unmapped fields are included in the response (default: false)
      # @option arguments [List] :filters Comma-separated list of filters to apply to the response (8.2+)
      # @option arguments [List] :types Comma-separated list of field types to include (8.2+)
      # @option arguments [Boolean] :include_empty_fields Whether fields without values are included (8.13+)
      # @option arguments [Hash] :body Optional body with `index_filter` and/or `runtime_mappings`
      #
      # Note: the HTTP layer only sends query parameters on GET requests, so this is
      # always a GET (which Elasticsearch accepts with a body).
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-field-caps.html
      #
      def field_caps(arguments = {} of Symbol => String)
        valid_params = [
          :fields,
          :allow_no_indices,
          :expand_wildcards,
          :ignore_unavailable,
          :include_unmapped,
          :filters,
          :types,
          :include_empty_fields,
        ]

        # Work on a copy: the utils below delete keys, and the caller's hash
        # (whatever its value type) must stay untouched.
        args = arguments.dup
        index_param = args[:index]? || ""
        body = args.has_key?(:body) ? args[:body] : nil

        path = Utils.__pathify(Utils.__encode_name_list(Utils.__list_argument(index_param)), "_field_caps")
        validated = Utils.__validate_and_extract_params args, valid_params
        validated.delete(:body)
        validated.delete(:index)

        # Normalise every value to a String in a separate hash (lists are joined,
        # booleans become explicit "true"/"false") instead of writing back into `arguments`.
        params = {} of Symbol => String
        validated.each do |key, value|
          params[key] = value.is_a?(Array) ? value.join(",") : value.to_s
        end

        method = "GET"

        perform_request(method, path, params, body).body
      end
    end
  end
end
