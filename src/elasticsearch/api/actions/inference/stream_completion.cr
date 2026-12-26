module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform completion inference, streaming the response (Elasticsearch 8.16+)
        #
        # Yields each server-sent event as it arrives. A `break` in the block stops
        # reading and closes the connection.
        #
        #     client.inference.stream_completion({:inference_id => "my-id", :body => {"input" => "hi"}}) do |event|
        #       event["completion"].as_a.each { |part| print part["delta"].as_s }
        #     end
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The request, e.g. {"input" => "text"} (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # Raises `Elasticsearch::ApiError` (or a subclass) on an HTTP error, and on an
        # `error` event in the middle of the stream.
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-inference-stream-inference
        #
        def stream_completion(arguments = {} of Symbol => String, &)
          valid_params = [
            :timeout, :inference_id,
          ]
          inference_id = __required_segment(arguments, :inference_id)
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:inference_id, :body]
          path = Utils.__pathify "_inference", "completion", inference_id, "_stream"

          __stream_inference(arguments, path, params, "inference.stream_completion") { |event| yield event }
        end

        private def __stream_inference(arguments, path : String, params, endpoint : String, &) : Nil
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          # Content-Type is set too: with :compatibility_version, Elasticsearch rejects a
          # versioned Content-Type next to an unversioned Accept.
          headers = {"Accept" => "text/event-stream", "Content-Type" => "application/json"}

          perform_request("POST", path, params, arguments[:body], headers, endpoint: endpoint) do |response|
            Elasticsearch::Helpers::ServerSentEvents.each(response.body_io) do |event, type|
              if type == "error"
                status = event["status"]?.try(&.as_i?) || 500
                raise_on_error(Common::Response.new(status, event, response.headers))
              end
              yield event
            end
          end
        end
      end
    end
  end
end
