module Elasticsearch
  module API
    module ML
      module Actions
        # Process any data buffered by an open anomaly detection job
        #
        # Deprecated in the Elasticsearch 9.x specification (not in 8.19).
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body The flush settings, such as `calc_interim` (optional)
        # @option arguments [String] :advance_time Generate results up to this time, even without data
        # @option arguments [Boolean] :calc_interim Calculate interim results
        # @option arguments [String] :end With `calc_interim`, end of the range to calculate
        # @option arguments [String] :skip_time Skip to this time without generating results
        # @option arguments [String] :start With `calc_interim`, start of the range to calculate
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def flush_job(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:advance_time, :calc_interim, :end, :skip_time, :start, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_flush"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
