module Elasticsearch
  module API
    module ML
      module Actions
        # Update a trained model deployment
        #
        # @option arguments [String] :model_id The model or deployment ID (*Required*)
        # @option arguments [Hash] :body Settings such as `number_of_allocations` or `adaptive_allocations`
        # @option arguments [Integer] :number_of_allocations Number of model allocations
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def update_trained_model_deployment(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          valid_params = [:number_of_allocations, :model_id]
          method = "POST"
          path = Utils.__pathify "_ml/trained_models", model_id, "deployment/_update"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
