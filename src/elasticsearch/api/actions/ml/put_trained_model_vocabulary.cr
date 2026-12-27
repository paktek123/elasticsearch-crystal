module Elasticsearch
  module API
    module ML
      module Actions
        # Upload the vocabulary of a natural language processing trained model
        #
        # @option arguments [String] :model_id The model ID (*Required*)
        # @option arguments [Hash] :body `vocabulary` (*Required*), and optional `merges` and `scores`
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_trained_model_vocabulary(arguments = {} of Symbol => String)
          model_id = Utils.__path_segment(arguments[:model_id]?, "model_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:model_id]
          method = "PUT"
          path = Utils.__pathify "_ml/trained_models", model_id, "vocabulary"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
