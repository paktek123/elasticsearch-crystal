module Elasticsearch
  module API
    module Actions
      # Estimate the recall and cost of approximate kNN search settings on a
      # `dense_vector` field, compared with a more thorough baseline
      # (Elasticsearch 9.6+, experimental).
      #
      # The field must use the `bbq_disk` index type, which needs a suitable license.
      #
      # @example Sample query vectors from the stored documents
      #
      #     client.knn_eval({:index => "vectors", :body => {
      #       "field"        => "vec",
      #       "k"            => 10,
      #       "query_source" => {"from" => "docs", "size" => 100},
      #       "knn_settings" => [{"visit_percentage" => 1}, {"visit_percentage" => 5}],
      #     }})
      #
      # @option arguments [String|Array] :index A comma-separated list (or array) of index names (*Required*)
      # @option arguments [Hash] :body The evaluation definition: `field`, `k`, `query_source`,
      #                                `knn_settings` and optionally `baseline` and `allow_exact_baseline`
      # @option arguments [Boolean] :ignore_unavailable Whether missing or closed indices are ignored
      # @option arguments [Boolean] :allow_no_indices Whether to allow wildcards that resolve to no open index
      # @option arguments [String|Array] :expand_wildcards The type of index that wildcard patterns can match
      # @option arguments [Boolean] :wait_for_completion Whether to wait for the evaluation to finish (default: true);
      #                                                  if `false`, the response holds a task identifier
      #
      # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-knn-eval
      #
      def knn_eval(arguments = {} of Symbol => String)
        index = Utils.__name_list(arguments[:index]?, "index")

        valid_params = [
          :ignore_unavailable,
          :allow_no_indices,
          :expand_wildcards,
          :wait_for_completion,
        ]

        body = arguments[:body]?
        method = body ? "POST" : "GET"
        path = Utils.__pathify(index, "_knn_eval")

        # `dup`: extraction deletes keys, and the caller's Hash must stay intact
        params = {} of Symbol => String | Bool
        Utils.__validate_and_extract_params(arguments.dup, valid_params).each do |k, v|
          params[k] = case v
                      when Array then v.map(&.to_s).join(",")
                      when Bool  then v
                      else            v.to_s
                      end
        end

        perform_request(method, path, params, body).body
      end
    end
  end
end
