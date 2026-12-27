module Elasticsearch
  module API
    module ML
      module Actions
        # Get usage statistics for anomaly detection jobs
        #
        # @option arguments [String, Array] :job_id Job IDs or group names, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_job_stats(arguments = {} of Symbol => String)
          job_id = arguments[:job_id]?.try { |id| Utils.__name_list(id, "job_id") } || ""
          valid_params = [:allow_no_match, :job_id]
          method = "GET"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_stats"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
