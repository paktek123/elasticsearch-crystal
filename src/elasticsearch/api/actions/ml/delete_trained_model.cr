module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a trained model that is not referenced by an ingest pipeline
        #
        # @option arguments [String] :model_id The model ID (*Required*)
        # @option arguments [Boolean] :force Delete even if the model is referenced or deployed
        # @option arguments [Time] :timeout Explicit operation timeout
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def delete_trained_model(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          valid_params = [:force, :timeout, :model_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/trained_models", model_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
