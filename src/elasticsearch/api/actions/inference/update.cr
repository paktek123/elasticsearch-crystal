module Elasticsearch
  module API
    module Inference
      module Actions
        # Update an inference endpoint
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Hash] :body The updated service_settings / task_settings (*Required*)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def update(arguments = {} of Symbol => String)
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
          path = Utils.__pathify "_inference", __optional_segment(arguments, :task_type), inference_id, "_update"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:task_type, :inference_id, :body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
