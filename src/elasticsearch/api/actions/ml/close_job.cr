module Elasticsearch
  module API
    module ML
      module Actions
        # Close an anomaly detection job
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body The settings, such as `force` or `timeout` (optional)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Boolean] :force Close the job even if it has failed or does not respond
        # @option arguments [Time] :timeout Time to wait for the job to close
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def close_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:allow_no_match, :force, :timeout, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_close"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
