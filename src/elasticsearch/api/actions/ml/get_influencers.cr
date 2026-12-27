module Elasticsearch
  module API
    module ML
      module Actions
        # Get influencer results of an anomaly detection job
        #
        # Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :job_id The job ID (*Required*)
        # @option arguments [Hash] :body Paging only, as `page` with `from` and `size` (optional); other settings are query parameters
        # @option arguments [Boolean] :desc Sort in descending order
        # @option arguments [String] :end End of the time range
        # @option arguments [Boolean] :exclude_interim Omit interim results
        # @option arguments [Integer] :from Number of results to skip
        # @option arguments [Float] :influencer_score Only return influencers with at least this score
        # @option arguments [Integer] :size Maximum number of results to return
        # @option arguments [String] :sort Field to sort by
        # @option arguments [String] :start Start of the time range
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-anomaly
        #
        def get_influencers(arguments = {} of Symbol => String)
          job_id = Utils.__path_segment(arguments[:job_id]?, "job_id")
          body = arguments[:body]?
          valid_params = [
            :desc, :end, :exclude_interim, :from, :influencer_score, :size, :sort,
            :start, :job_id,
          ]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/anomaly_detectors", job_id, "results/influencers"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:job_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
