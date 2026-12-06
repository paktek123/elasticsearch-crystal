module Elasticsearch
  module API
    module Inference
      module Actions
        # Perform inference on an endpoint
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Hash] :body The request, e.g. {"input" => "text"} (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def inference(arguments = {} of Symbol => String)
          inference(arguments, arguments[:task_type]?.try(&.as(String)) || "")
        end

        # :nodoc:
        def inference(arguments, task_type : String)
          if !arguments.has_key?(:inference_id)
            raise ArgumentError.new("Required argument 'inference_id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :timeout,
          ]
          method = "POST"
          path = Utils.__pathify "_inference",
            Utils.__escape(task_type),
            Utils.__escape(arguments[:inference_id].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
