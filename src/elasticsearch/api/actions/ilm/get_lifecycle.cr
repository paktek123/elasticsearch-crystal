module Elasticsearch
  module API
    module ILM
      module Actions
        # Get one (or, without :policy, all) index lifecycle policies
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def get_lifecycle(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          policy = arguments.delete(:policy) || ""

          method = "GET"
          path = Utils.__pathify("_ilm", "policy", Utils.__escape(policy.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
