module Elasticsearch
  module API
    module ML
      module Actions
        # Open an anomaly detection job
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body The settings, such as `timeout` (optional)
        # @option arguments [Time] :timeout Time to wait for the job to open
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def open_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:timeout, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_open"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
