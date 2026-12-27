module Elasticsearch
  module API
    module ML
      module Actions
        # Create an anomaly detection job
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body The job configuration, such as `analysis_config` and `data_description` (*Required*)
        # @option arguments [Boolean] :allow_no_indices Allow wildcard expressions that match no index (used with `datafeed_config`)
        # @option arguments [String] :expand_wildcards Which indices wildcards match (used with `datafeed_config`)
        # @option arguments [Boolean] :ignore_throttled Ignore frozen indices (deprecated; used with `datafeed_config`)
        # @option arguments [Boolean] :ignore_unavailable Ignore unavailable indices (used with `datafeed_config`)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:allow_no_indices, :expand_wildcards, :ignore_throttled, :ignore_unavailable, :job_id]
          method = "PUT"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
