module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform text embedding inference (shortcut for {#inference} with task_type "text_embedding")
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def text_embedding(arguments = {} of Symbol => String)
          __perform_inference(arguments, "text_embedding", "inference.text_embedding")
        end
      end
    end
  end
end
