module Elasticsearch
  module API
    module SLM
      module Actions
        # Get one (or, without :policy_id, all) snapshot lifecycle policies
        #
        # @option arguments [String, Array] :policy_id Comma separated list of policy IDs; omit to return all policies
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-get-policy.html
        #
        def get_lifecycle(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          policy_id = ""
          if arguments.has_key?(:policy_id)
            policy_id = Utils.__required_path_list(arguments.delete(:policy_id), "policy_id")
          end

          method = "GET"
          path = Utils.__pathify("_slm", "policy", policy_id)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
