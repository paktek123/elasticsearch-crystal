module Elasticsearch
  module API
    module ML
      module Actions
        # Enable or disable upgrade mode, which temporarily halts machine learning jobs and datafeeds
        #
        # @option arguments [Boolean] :enabled Whether upgrade mode is on
        # @option arguments [Time] :timeout Time to wait for the request to complete
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def set_upgrade_mode(arguments = {} of Symbol => String)
          valid_params = [:enabled, :timeout]
          method = "POST"
          path = Utils.__pathify "_ml/set_upgrade_mode"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
