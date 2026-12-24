module Elasticsearch
  module API
    module ML
      module Actions
        # Create a trained model
        #
        # @option arguments [String] :model_id The model ID (*Required*)
        # @option arguments [Hash] :body The model definition and configuration (*Required*)
        # @option arguments [Boolean] :defer_definition_decompression Do not decompress and validate the definition now
        # @option arguments [Boolean] :wait_for_completion Wait for all child operations (such as model download)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def put_trained_model(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:defer_definition_decompression, :wait_for_completion, :model_id]
          method = "PUT"
          path = Utils.__pathify "_ml/trained_models", model_id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
