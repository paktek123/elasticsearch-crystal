module Elasticsearch
  module API
    module ML
      module Actions
        # Get the progress of model snapshot upgrades
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String, Array] :snapshot_id A snapshot ID or a list of them (*Required*)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_model_snapshot_upgrade_stats(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          snapshot_id = Utils.__name_list(arguments[:snapshot_id]? || "", "snapshot_id")
          valid_params = [:allow_no_match, :job_id, :snapshot_id]
          method = "GET"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "model_snapshots", snapshot_id, "_upgrade/_stats"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :snapshot_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
