module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform sparse embedding inference (shortcut for {#inference} with task_type "sparse_embedding")
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def sparse_embedding(arguments = {} of Symbol => String)
          __perform_inference(arguments, "sparse_embedding", "inference.sparse_embedding")
        end
      end
    end
  end
end
