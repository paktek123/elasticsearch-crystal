module Elasticsearch
  module API
    module ML
      module Actions
        # Delete forecasts of an anomaly detection job
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String, Array] :forecast_id Forecast IDs (optional; omit to delete all)
        # @option arguments [Boolean] :allow_no_forecasts Do not fail when there are no forecasts
        # @option arguments [Time] :timeout Time to wait for the deletion
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_forecast(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          forecast_id = arguments.has_key?(:forecast_id) ? Utils.__name_list(arguments[:forecast_id]?, "forecast_id") : ""
          valid_params = [:allow_no_forecasts, :timeout, :job_id, :forecast_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "_forecast", forecast_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :forecast_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
