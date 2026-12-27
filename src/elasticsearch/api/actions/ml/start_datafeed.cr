module Elasticsearch
  module API
    module ML
      module Actions
        # Start a datafeed; its anomaly detection job must be open
        #
        # @option arguments [String] :datafeed_id The datafeed ID (*Required*)
        # @option arguments [Hash] :body The settings, such as `start` and `end` (optional)
        # @option arguments [String] :start Time to start reading data from
        # @option arguments [String] :end Time to stop at; omit to run in real time
        # @option arguments [Time] :timeout Time to wait for the datafeed to start
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def start_datafeed(arguments = {} of Symbol => String)
          datafeed_id = Utils.__path_segment(arguments[:datafeed_id]?, "datafeed_id")
          body = arguments[:body]?
          valid_params = [:end, :start, :timeout, :datafeed_id]
          method = "POST"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id, "_start"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
