module Elasticsearch
  module API
    module ML
      module Actions
        # Reset an anomaly detection job, deleting its model state and results. The job must be closed.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Boolean] :wait_for_completion Wait until the job is reset
        # @option arguments [Boolean] :delete_user_annotations Also delete annotations added by users
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def reset_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:wait_for_completion, :delete_user_annotations, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_reset"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
