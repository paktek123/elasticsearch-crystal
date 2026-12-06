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
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_inference",
            (arguments[:task_type]? ? Utils.__escape(arguments[:task_type].as(String)) : ""),
            (arguments[:inference_id]? ? Utils.__escape(arguments[:inference_id].as(String)) : "")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
