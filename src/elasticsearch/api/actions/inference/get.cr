module Elasticsearch
  module API
    module Inference
      module Actions
        # Get one or all inference endpoints
        #
        # @option arguments [String] :task_type The task type (optional)
        # @option arguments [String] :inference_id The inference endpoint ID (optional; omit to list all)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def get(arguments = {} of Symbol => String)
          valid_params = [:task_type, :inference_id]
          method = "GET"
          task_type = __optional_segment(arguments, :task_type)
          inference_id = __optional_segment(arguments, :inference_id)
          # A single path segment is an inference ID for Elasticsearch, so a task type
          # alone is sent as `_inference/{task_type}/_all`.
          inference_id = "_all" if !task_type.empty? && inference_id.empty?
          path = Utils.__pathify "_inference", task_type, inference_id
          params = Utils.__validate_and_extract_params arguments, valid_params, [:task_type, :inference_id]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
