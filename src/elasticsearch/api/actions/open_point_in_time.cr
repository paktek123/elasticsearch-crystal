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
      # @option arguments [Hash] :body Optional body, e.g. `{"index_filter" => {...}}`
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/point-in-time-api.html
      #
      def open_point_in_time(arguments = {} of Symbol => String)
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
        ]

        method = "POST"
        index = arguments.delete(:index)
        body = arguments.delete(:body)
        path = Utils.__pathify(Utils.__listify(index.to_s), "_pit")

        extracted = Utils.__validate_and_extract_params arguments, valid_params
        params = {} of Symbol => String
        extracted.each { |k, v| params[k] = v.to_s }

        perform_request(method, path, params, body).body
      end
    end
  end
end
