module Elasticsearch
  module API
    module Streams
      module Actions
        # Get the status of the streams. Experimental, Elasticsearch 9.1+.
        # 9.1.x releases only serve it with the `logs_stream` feature flag.
        #
        # The response has one `{"enabled" => Bool}` entry per stream: `logs`, and also
        # `logs.otel` and `logs.ecs` on 9.4+.
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/docs/api/elasticsearch/operation/operation-streams-status
        #
        def status(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          method = "GET"
          path = "_streams/status"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
