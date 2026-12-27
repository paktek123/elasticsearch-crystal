module Elasticsearch
  module API
    module ML
      module Actions
        # Upload one part of a trained model definition
        #
        # @option arguments [String] :model_id The model ID (*Required*)
        # @option arguments [Integer] :part The part number, starting at 0 (*Required*)
        # @option arguments [Hash] :body `definition` (base64), `total_definition_length` and `total_parts` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_trained_model_definition_part(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          part = Utils.__path_segment(arguments[:part]?, "part")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:model_id, :part]
          method = "PUT"
          path = Utils.__pathify "_ml/trained_models", model_id, "definition", part
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id, :part]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
