module Elasticsearch
  module API
    module ML
      module Actions
        # Stop a trained model deployment
        #
        # @option arguments [String] :model_id The model or deployment ID (*Required*)
        # @option arguments [Boolean] :allow_no_match Do not fail when nothing matches
        # @option arguments [Boolean] :force Stop even if the deployment is used by ingest pipelines
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def stop_trained_model_deployment(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          valid_params = [:allow_no_match, :force, :model_id]
          method = "POST"
          path = Utils.__pathify "_ml/trained_models", model_id, "deployment/_stop"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
