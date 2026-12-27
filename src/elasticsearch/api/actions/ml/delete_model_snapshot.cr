module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a model snapshot; the job's current snapshot cannot be deleted
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String] :snapshot_id The snapshot ID (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def delete_model_snapshot(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          snapshot_id = Utils.__path_segment(arguments[:snapshot_id]?, "snapshot_id")
          valid_params = [:job_id, :snapshot_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "model_snapshots", snapshot_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :snapshot_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
