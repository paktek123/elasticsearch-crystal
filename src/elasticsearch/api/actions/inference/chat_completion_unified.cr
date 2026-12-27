module Elasticsearch
  module API
    module Inference
      module Actions
        # Alias of {#chat_completion_streaming}, under the name this API has in the
        # 8.19 and 9.x specifications
        def chat_completion_unified(arguments = {} of Symbol => String, &)
          chat_completion_streaming(arguments) { |event| yield event }
        end

        # Perform chat completion inference, streaming the response (Elasticsearch 8.18+)
        #
        # Yields each server-sent event as it arrives. A `break` in the block stops
        # reading and closes the connection.
        #
        #     body = {"messages" => [{"role" => "user", "content" => "hi"}]}
        #     client.inference.chat_completion_streaming({:inference_id => "my-id", :body => body}) do |event|
        #       print event.dig?("choices", 0, "delta", "content").try(&.as_s?)
        #     end
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request, e.g. {"messages" => [...]} (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # Raises `Elasticsearch::ApiError` (or a subclass) on an HTTP error, and on an
        # `error` event in the middle of the stream.
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-inference-chat-completion-unified
        #
        def chat_completion_streaming(arguments = {} of Symbol => String, &)
          valid_params = [
            :timeout, :inference_id,
          ]
          inference_id = __required_segment(arguments, :inference_id)
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:inference_id, :body]
          path = Utils.__pathify "_inference", "chat_completion", inference_id, "_stream"

          __stream_inference(arguments, path, params, "inference.chat_completion_unified") { |event| yield event }
        end
      end
    end
  end
end
