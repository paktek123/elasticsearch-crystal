module Elasticsearch
  module API
    module ML
      module Actions
        # Get usage statistics for trained models
        #
        # @option arguments [String, Array] :model_id Model IDs or aliases, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Integer] :from Number of models to skip
        # @option arguments [Integer] :size Maximum number of models to return
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-trained-model
        #
        def get_trained_models_stats(arguments = {} of Symbol => String)
          model_id = arguments[:model_id]?.try { |id| Utils.__name_list(id, "model_id") } || ""
          valid_params = [:allow_no_match, :from, :size, :model_id]
          method = "GET"
          path = Utils.__pathify "_ml/trained_models", model_id, "_stats"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:model_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
