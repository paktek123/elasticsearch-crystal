module Elasticsearch
  module API
    module ILM
      module Actions
        # Get one (or, without :policy, all) index lifecycle policies
        #
        # @option arguments [String] :policy The name of the policy (all policies when omitted)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-get-lifecycle.html
        #
        def get_lifecycle(arguments = {} of Symbol => String)
          arguments = arguments.dup
          valid_params = [:master_timeout, :timeout]

          policy = arguments.delete(:policy) || ""

          method = "GET"
          path = Utils.__pathify("_ilm", "policy", Utils.__encode_segment(policy.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
