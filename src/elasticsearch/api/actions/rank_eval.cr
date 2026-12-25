module Elasticsearch
  module API
    module Actions
      # Evaluate the quality of ranked search results over a set of typical search queries.
      #
      # @example
      #
      #     client.rank_eval({:index => "test_index", :body => {
      #       "requests" => [{"id" => "q1", "request" => {"query" => {"match" => {"title" => "foo"}}},
      #                       "ratings" => [{"_index" => "test_index", "_id" => "1", "rating" => 1}]}],
      #       "metric" => {"precision" => {"k" => 10}},
      #     }})
      #
      # @option arguments [String|Array] :index A comma-separated list (or array) of index names
      # @option arguments [Hash] :body The requests, their ratings and the metric (*Required*)
      # @option arguments [Boolean] :allow_no_indices Whether to allow wildcards that resolve to no index
      # @option arguments [String|Array] :expand_wildcards The type of index that wildcard patterns can match
      # @option arguments [Boolean] :ignore_unavailable Whether missing or closed indices are ignored
      # @option arguments [String] :search_type Search operation type
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-rank-eval
      #
      def rank_eval(arguments = {} of Symbol => String)
        raise ArgumentError.new("Required argument 'body' missing") unless arguments[:body]?

        index = arguments[:index]?
        path = Utils.__pathify(index ? Utils.__name_list(index, "index") : "", "_rank_eval")

        valid_params = [:allow_no_indices, :expand_wildcards, :ignore_unavailable, :search_type]

        params = {} of Symbol => String | Bool
        # `dup`: extraction deletes keys, and the caller's Hash must stay intact
        Utils.__validate_and_extract_params(arguments.dup, valid_params).each do |k, v|
          params[k] = case v
                      when Array then v.map(&.to_s).join(",")
                      when Bool  then v
                      else            v.to_s
                      end
        end

        perform_request("POST", path, params, arguments[:body]?).body
      end
    end
  end
end
