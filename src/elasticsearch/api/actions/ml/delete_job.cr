module Elasticsearch
  module API
    module ML
      module Actions
        # Delete an anomaly detection job
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Boolean] :force Delete the job even if it is open
        # @option arguments [Boolean] :delete_user_annotations Also delete annotations added by users
        # @option arguments [Boolean] :wait_for_completion Wait until the job is deleted
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:force, :delete_user_annotations, :wait_for_completion, :job_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
