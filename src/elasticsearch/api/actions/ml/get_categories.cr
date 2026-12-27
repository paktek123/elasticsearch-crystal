module Elasticsearch
  module API
    module ML
      module Actions
        # Get categories found by an anomaly detection job
        #
        # Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String, Integer] :category_id ID of a single category (optional)
        # @option arguments [Hash] :body Paging only, as `page` with `from` and `size` (optional); other settings are query parameters
        # @option arguments [Integer] :from Number of results to skip
        # @option arguments [String] :partition_field_value Only return categories of this partition
        # @option arguments [Integer] :size Maximum number of results to return
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_categories(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          category_id = arguments.has_key?(:category_id) ? Utils.__path_segment(arguments[:category_id]?, "category_id") : ""
          body = arguments[:body]?
          valid_params = [:from, :partition_field_value, :size, :job_id, :category_id]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "results/categories", category_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :category_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
