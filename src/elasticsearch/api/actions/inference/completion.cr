module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform completion inference (shortcut for {#inference} with task_type "completion")
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def completion(arguments = {} of Symbol => String)
          __perform_inference(arguments, "completion", "inference.completion")
        end
      end
    end
  end
end
