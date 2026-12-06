module Elasticsearch
  module API
    module Inference
      module Actions
        # Delete an inference endpoint
        #
        # @option arguments [String] :task_type The task type (*Required*)
        # @option arguments [String] :inference_id The inference endpoint ID (*Required*)
        # @option arguments [Boolean] :dry_run Only report which pipelines/indices use the endpoint
        # @option arguments [Boolean] :force Delete even if the endpoint is in use
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def delete(arguments = {} of Symbol => String)
          if !arguments.has_key?(:task_type)
            raise ArgumentError.new("Required argument 'task_type' missing")
          end
          if !arguments.has_key?(:inference_id)
            raise ArgumentError.new("Required argument 'inference_id' missing")
          end
          valid_params = [
            :dry_run,
            :force,
          ]
          method = "DELETE"
          path = Utils.__pathify "_inference", Utils.__escape(arguments[:task_type].as(String)),
            Utils.__escape(arguments[:inference_id].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
