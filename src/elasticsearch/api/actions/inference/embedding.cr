module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform dense embedding inference on text or multimodal input, using an endpoint of the
        # "embedding" task type.
        #
        # Experimental. Requires Elasticsearch 9.4+.
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body: `input` (a string, a `content` object, or an
        #   array of either), and optionally `input_type` and `task_settings` (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def embedding(arguments = {} of Symbol => String)
          __perform_inference(arguments, "embedding", "inference.embedding")
        end
      end
    end
  end
end
