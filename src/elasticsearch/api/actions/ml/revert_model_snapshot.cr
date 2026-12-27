module Elasticsearch
  module API
    module ML
      module Actions
        # Revert an anomaly detection job to a model snapshot; the job must be closed
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String] :snapshot_id The snapshot ID (*Required*)
        # @option arguments [Hash] :body The settings, such as `delete_intervening_results` (optional)
        # @option arguments [Boolean] :delete_intervening_results Delete results newer than the snapshot
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def revert_model_snapshot(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          snapshot_id = Utils.__path_segment(arguments[:snapshot_id]?, "snapshot_id")
          body = arguments[:body]?
          valid_params = [:delete_intervening_results, :job_id, :snapshot_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "model_snapshots", snapshot_id, "_revert"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :snapshot_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
