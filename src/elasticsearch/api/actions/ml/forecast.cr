module Elasticsearch
  module API
    module ML
      module Actions
        # Forecast the future behavior of a time series. The job must be open.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body The forecast settings, such as `duration` (optional)
        # @option arguments [Time] :duration How far into the future to forecast
        # @option arguments [Time] :expires_in How long the forecast results are kept
        # @option arguments [String] :max_model_memory Maximum memory the forecast can use
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def forecast(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          valid_params = [:duration, :expires_in, :max_model_memory, :job_id]
          method = "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_forecast"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
