module Elasticsearch
  module API
    module Inference
      module Actions
        # Delete an inference endpoint
        #
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [Boolean] :dry_run Only report which pipelines/indices use the endpoint
        # @option arguments [Boolean] :force Delete even if the endpoint is in use
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def delete(arguments = {} of Symbol => String)
          inference_id = __required_segment(arguments, :inference_id)
          valid_params = [
            :dry_run,
            :force,
            :task_type,
            :inference_id,
          ]
          method = "DELETE"
          path = Utils.__pathify "_inference", __optional_segment(arguments, :task_type), inference_id
          params = Utils.__validate_and_extract_params arguments, valid_params, [:task_type, :inference_id]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
