module Elasticsearch
  module API
    module ML
      module Actions
        # Delete expired machine learning results, model snapshots and forecasts
        #
        # @option arguments [String] :job_id Only delete data of this job (optional; omit for all)
        # @option arguments [Hash] :body Optional `requests_per_second` and `timeout`
        # @option arguments [Float] :requests_per_second Throttle for the deletion requests
        # @option arguments [Time] :timeout How long the deletion may run
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_expired_data(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :job_id)
          job_id = arguments[:job_id]?.try { |id| Utils.__path_segment(id, "job_id") } || ""
          valid_params = [:requests_per_second, :timeout, :job_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/_delete_expired_data", job_id
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
