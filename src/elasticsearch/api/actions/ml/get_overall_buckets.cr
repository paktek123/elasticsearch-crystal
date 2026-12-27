module Elasticsearch
  module API
    module ML
      module Actions
        # Get bucket results summarized across one or more anomaly detection jobs
        #
        # Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String, Array] :job_id Job IDs or group names, wildcards or `_all` (*Required*)
        # @option arguments [Hash] :body The same settings as a request body (optional)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [String] :bucket_span Span of the overall buckets
        # @option arguments [String] :end End of the time range
        # @option arguments [Boolean] :exclude_interim Omit interim results
        # @option arguments [Float] :overall_score Only return overall buckets with at least this score
        # @option arguments [String] :start Start of the time range
        # @option arguments [Integer] :top_n Number of top job bucket scores to average
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_overall_buckets(arguments = {} of Symbol => String)
          job_id = Utils.__name_list(arguments[:job_id]?, "job_id")
          body = arguments[:body]?
          valid_params = [
            :allow_no_match, :bucket_span, :end, :exclude_interim, :overall_score,
            :start, :top_n, :job_id,
          ]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "results/overall_buckets"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
