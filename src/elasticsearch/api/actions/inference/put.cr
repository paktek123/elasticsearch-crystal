module Elasticsearch
  module API
    module Inference
      module Actions
        # Create an inference endpoint
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Hash] :body The endpoint definition: service and service_settings (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def put(arguments = {} of Symbol => String)
          if !arguments.has_key?(:inference_id)
            raise ArgumentError.new("Required argument 'inference_id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :timeout,
          ]
          method = "PUT"
          path = Utils.__pathify "_inference",
            (arguments[:task_type]? ? Utils.__escape(arguments[:task_type].as(String)) : ""),
            Utils.__escape(arguments[:inference_id].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
