module Elasticsearch
  module API
    module Inference
      module Actions
        # Create an inference endpoint
        #
        # Note: the body can carry provider credentials (`service_settings.api_key`). The client
        # speaks plain HTTP only, so use this over a trusted network or a TLS-terminating proxy.
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Hash] :body The endpoint definition: service and service_settings (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def put(arguments = {} of Symbol => String)
          __put_endpoint(arguments, __optional_segment(arguments, :task_type), "inference.put")
        end

        # Shared by {#put} and the `put_<service>` methods.
        private def __put_endpoint(arguments, task_type : String, endpoint : String)
          inference_id = __required_segment(arguments, :inference_id)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :timeout,
            :task_type,
            :inference_id,
          ]
          method = "PUT"
          path = Utils.__pathify "_inference", task_type, inference_id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:task_type, :inference_id, :body]

          perform_request(method, path, params, body, endpoint: endpoint).body
        end
      end
    end
  end
end
