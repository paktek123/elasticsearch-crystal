module Elasticsearch
  module API
    module ML
      module Actions
        # Get configuration information for trained models
        #
        # @option arguments [String, Array] :model_id Model IDs or aliases, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Boolean] :decompress_definition Return the model definition decompressed
        # @option arguments [Boolean] :exclude_generated Omit generated fields
        # @option arguments [Integer] :from Number of models to skip
        # @option arguments [String] :include Comma-separated optional fields to include
        # @option arguments [Integer] :size Maximum number of models to return
        # @option arguments [String] :tags Comma-separated tags the models must have
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def get_trained_models(arguments = {} of Symbol => String)
          model_id = arguments[:model_id]?.try { |id| Utils.__name_list(id, "model_id") } || ""
          valid_params = [
            :allow_no_match, :decompress_definition, :exclude_generated,
            :from, :include, :size, :tags, :model_id,
          ]
          method = "GET"
          path = Utils.__pathify "_ml/trained_models", model_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
