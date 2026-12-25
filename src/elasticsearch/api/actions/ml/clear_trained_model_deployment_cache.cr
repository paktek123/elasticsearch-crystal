module Elasticsearch
  module API
    module ML
      module Actions
        # Clear the inference cache of a trained model deployment
        #
        # @option arguments [String] :model_id The model or deployment ID (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def clear_trained_model_deployment_cache(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          valid_params = [:model_id]
          method = "POST"
          path = Utils.__pathify "_ml/trained_models", model_id, "deployment/cache/_clear"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
