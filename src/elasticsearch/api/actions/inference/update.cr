module Elasticsearch
  module API
    module Inference
      module Actions
        # Update an inference endpoint
        #
        # @option arguments [String] :task_type The task type (*Required*)
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Hash] :body The updated service_settings / task_settings (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def update(arguments = {} of Symbol => String)
          if !arguments.has_key?(:task_type)
            raise ArgumentError.new("Required argument 'task_type' missing")
          end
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
          path = Utils.__pathify "_inference", Utils.__escape(arguments[:task_type].as(String)),
            Utils.__escape(arguments[:inference_id].as(String)), "_update"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
