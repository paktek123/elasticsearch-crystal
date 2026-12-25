module Elasticsearch
  module API
    module SLM
      module Actions
        # Create or update a snapshot lifecycle policy
        #
        # @option arguments [String] :policy_id The ID of the policy (*Required*)
        # @option arguments [Hash] :body The policy definition (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-put-policy.html
        #
        def put_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:policy_id) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'policy_id' or 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          policy_id = arguments.delete(:policy_id)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_slm", "policy", Utils.__path_segment(policy_id.as?(String), "policy_id"))
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
