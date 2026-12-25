module Elasticsearch
  module API
    module ML
      module Actions
        # Run inference on documents with a deployed trained model
        #
        # @option arguments [String] :model_id The model or deployment ID (*Required*)
        # @option arguments [Hash] :body The `docs` to infer on and optional `inference_config` (*Required*)
        # @option arguments [Time] :timeout Time to wait for inference results
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def infer_trained_model(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:timeout, :model_id]
          method = "POST"
          path = Utils.__pathify "_ml/trained_models", model_id, "_infer"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
