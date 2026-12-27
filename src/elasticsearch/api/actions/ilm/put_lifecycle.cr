module Elasticsearch
  module API
    module ILM
      module Actions
        # Create or update an index lifecycle policy
        #
        # @option arguments [String] :policy The name of the policy (*Required*)
        # @option arguments [Hash] :body The policy definition (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-put-lifecycle.html
        #
        def put_lifecycle(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :policy)
          arguments = arguments.dup
          if !arguments.has_key?(:policy) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'policy' or 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]

          policy = arguments.delete(:policy)
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_ilm", "policy", Utils.__encode_segment(policy.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
