module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a trained model alias
        #
        # @option arguments [String] :model_id The model the alias refers to (*Required*)
        # @option arguments [String] :model_alias The alias name (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def delete_trained_model_alias(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          model_alias = Utils.__path_segment(arguments[:model_alias]?, "model_alias")
          valid_params = [:model_id, :model_alias]
          method = "DELETE"
          path = Utils.__pathify "_ml/trained_models", model_id, "model_aliases", model_alias
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id, :model_alias]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
