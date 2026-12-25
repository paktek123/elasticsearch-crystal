module Elasticsearch
  module API
    module Inference
      module Actions
        # Get the inference region policy (Elasticsearch 9.5+)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def get_region_policy(arguments = {} of Symbol => String)
          method = "GET"
          path = "_inference/_region_policy"
          params = Utils.__validate_and_extract_params arguments
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
