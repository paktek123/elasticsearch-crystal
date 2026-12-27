module Elasticsearch
  module API
    module Actions
      # Open a point in time (PIT) that can be used to paginate consistently over an index
      # with `search` and `search_after`. Returns a JSON response containing the PIT `id`.
      #
      # @example Open a PIT for 1 minute
      #
      #     client.open_point_in_time({:index => "myindex", :keep_alive => "1m"})
      #
      # @option arguments [List] :index A comma-separated list of index names to open the point in time for (required)
      # @option arguments [Duration] :keep_alive Extend the length of time the point in time is kept alive (required)
      # @option arguments [Boolean] :ignore_unavailable Whether specified concrete indices should be ignored when unavailable
      # @option arguments [String] :preference Specify the node or shard the operation should be performed on
      # @option arguments [String] :routing Specific routing value
      # @option arguments [String] :expand_wildcards Type of index that wildcard patterns can match
      # @option arguments [Boolean] :allow_partial_search_results Whether to tolerate unavailable shards
      # @option arguments [Number] :max_concurrent_shard_requests Maximum number of shards opened concurrently
      # @option arguments [Hash] :body Optional body, e.g. `{"index_filter" => {...}}`
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/point-in-time-api.html
      #
      def open_point_in_time(arguments = {} of Symbol => String)
        arguments = arguments.dup
        if !arguments.has_key?(:index)
          raise ArgumentError.new("Required argument 'index' missing")
        end

        if !arguments.has_key?(:keep_alive)
          raise ArgumentError.new("Required argument 'keep_alive' missing")
        end

        valid_params = [
          :keep_alive,
          :ignore_unavailable,
          :preference,
          :routing,
          :expand_wildcards,
          :allow_partial_search_results,
          :max_concurrent_shard_requests,
        ]

        method = "POST"
        index = arguments.delete(:index)
        body = arguments.delete(:body)

        # Accept a String ("a,b") or an Array of names; encode each name as a path segment
        names = index.is_a?(Array) ? index.map(&.to_s) : index.to_s.split(',')
        names = names.reject(&.empty?)
        raise ArgumentError.new("Required argument 'index' must name at least one index") if names.empty?
        indices = names.map { |n| URI.encode_www_form(n, space_to_plus: false) }.join(",")
        path = Utils.__pathify(indices, "_pit")

        extracted = Utils.__validate_and_extract_params arguments, valid_params
        query = {} of String => String
        extracted.each { |k, v| query[k.to_s] = v.to_s }

        # Values are already Strings, so "false" is sent as `false` (not as an empty flag).
        perform_request(method, path, query, body).body
      end
    end
  end
end
