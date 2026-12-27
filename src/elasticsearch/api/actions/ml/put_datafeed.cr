module Elasticsearch
  module API
    module ML
      module Actions
        # Create a datafeed, which feeds index data to an anomaly detection job
        #
        # @option arguments [String] :datafeed_id The datafeed ID (*Required*)
        # @option arguments [Hash] :body The datafeed configuration, such as `job_id` and `indices` (*Required*)
        # @option arguments [Boolean] :allow_no_indices Allow wildcard expressions that match no index
        # @option arguments [String] :expand_wildcards Which indices wildcards match
        # @option arguments [Boolean] :ignore_throttled Ignore frozen indices (deprecated)
        # @option arguments [Boolean] :ignore_unavailable Ignore unavailable indices
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def put_datafeed(arguments = {} of Symbol => String)
          datafeed_id = Utils.__path_segment(arguments[:datafeed_id]?, "datafeed_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          body = arguments[:body]
          valid_params = [:allow_no_indices, :expand_wildcards, :ignore_throttled, :ignore_unavailable, :datafeed_id]
          method = "PUT"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
