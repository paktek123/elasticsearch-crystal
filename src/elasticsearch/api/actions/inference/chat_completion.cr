module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform non-streaming chat completion, using an endpoint of the `chat_completion` task type.
        # The response is a single JSON body; for streaming use
        # {#chat_completion_streaming}.
        #
        # Requires Elasticsearch 9.6+. Elasticsearch 9.6 specification and elasticsearch-py 9.6.0 call
        # this API `inference.non_streaming_chat_completion`; it has since been renamed to
        # `inference.chat_completion`.
        #
        # Error bodies are `{"error" => {"code", "message", "type"}}`; the `reason` of the raised
        # {Elasticsearch::ApiError} is the `message`.
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request body: `messages`, and optionally `model`,
        #   `tools` and other chat completion options (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def chat_completion(arguments = {} of Symbol => String)
          __perform_inference(arguments, "chat_completion", "inference.chat_completion")
        end
      end
    end
  end
end
