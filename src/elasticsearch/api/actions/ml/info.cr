module Elasticsearch
  module API
    module ML
      module Actions
        # Get machine learning defaults and limits
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def info(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_ml/info"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
