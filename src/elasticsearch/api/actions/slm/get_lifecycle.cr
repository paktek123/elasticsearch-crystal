module Elasticsearch
  module API
    module SLM
      module Actions
        # Get one (or, without :policy_id, all) snapshot lifecycle policies
        #
        # @option arguments [String] :policy_id The ID of the policy (all policies when omitted)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-get-policy.html
        #
        def get_lifecycle(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          policy_id = arguments.delete(:policy_id) || ""

          method = "GET"
          path = Utils.__pathify("_slm", "policy", Utils.__encode_segment(policy_id.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
