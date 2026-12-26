module Elasticsearch
  module API
    module SLM
      module Actions
        # Take a snapshot now, according to a snapshot lifecycle policy
        #
        # @option arguments [String] :policy_id The ID of the policy (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-execute-lifecycle.html
        #
        def execute_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:policy_id)
            raise ArgumentError.new("Required argument 'policy_id' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          policy_id = arguments.delete(:policy_id)
          method = "PUT"
          path = Utils.__pathify("_slm", "policy", Utils.__path_segment(policy_id.as?(String), "policy_id"), "_execute")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          # Triggers work, so never retried once sent
          perform_request(method, path, params, body, retry: false).body
        end
      end
    end
  end
end
