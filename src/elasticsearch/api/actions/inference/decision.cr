module Elasticsearch
  module API
    module Inference
      module Actions
        # Answer the named questions of a `decision` endpoint about an input.
        #
        # Experimental. Requires Elasticsearch 9.6+.
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body: `input`, and optionally
        #   `task_settings` (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def decision(arguments = {} of Symbol => String)
          __perform_inference(arguments, "decision", "inference.decision")
        end
      end
    end
  end
end
