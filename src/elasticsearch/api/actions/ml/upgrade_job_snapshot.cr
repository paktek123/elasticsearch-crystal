module Elasticsearch
  module API
    module ML
      module Actions
        # Upgrade a model snapshot to the current major version
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String] :snapshot_id The snapshot ID (*Required*)
        # @option arguments [Time] :timeout Time to wait for the request to complete
        # @option arguments [Boolean] :wait_for_completion Wait until the upgrade is done
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def upgrade_job_snapshot(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          snapshot_id = Utils.__path_segment(arguments[:snapshot_id]?, "snapshot_id")
          valid_params = [:timeout, :wait_for_completion, :job_id, :snapshot_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "model_snapshots", snapshot_id, "_upgrade"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :snapshot_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
