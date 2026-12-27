module Elasticsearch
  module API
    module ML
      module Actions
        # Get configuration information for anomaly detection jobs
        #
        # @option arguments [String, Array] :job_id Job IDs or group names, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Boolean] :exclude_generated Omit generated fields
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_jobs(arguments = {} of Symbol => String)
          job_id = arguments[:job_id]?.try { |id| Utils.__name_list(id, "job_id") } || ""
          valid_params = [:allow_no_match, :exclude_generated, :job_id]
          method = "GET"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
