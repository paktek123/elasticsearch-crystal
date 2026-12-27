module Elasticsearch
  module API
    module ML
      module Actions
        # Get bucket results of an anomaly detection job
        #
        # Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [String, Integer] :timestamp Timestamp of a single bucket (optional)
        # @option arguments [Hash] :body The same settings as a request body, with paging under `page` (optional)
        # @option arguments [Float] :anomaly_score Only return buckets with at least this anomaly score
        # @option arguments [Boolean] :desc Sort in descending order
        # @option arguments [String] :end End of the time range
        # @option arguments [Boolean] :exclude_interim Omit interim results
        # @option arguments [Boolean] :expand Include anomaly records
        # @option arguments [Integer] :from Number of results to skip
        # @option arguments [Integer] :size Maximum number of results to return
        # @option arguments [String] :sort Field to sort by
        # @option arguments [String] :start Start of the time range
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_buckets(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          timestamp = arguments.has_key?(:timestamp) ? Utils.__path_segment(arguments[:timestamp]?, "timestamp") : ""
          body = arguments[:body]?
          valid_params = [
            :anomaly_score, :desc, :end, :exclude_interim, :expand, :from, :size, :sort,
            :start, :job_id, :timestamp,
          ]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "results/buckets", timestamp
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id, :timestamp]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
