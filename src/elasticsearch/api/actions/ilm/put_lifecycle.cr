module Elasticsearch
  module API
    module ILM
      module Actions
        # Create or update an index lifecycle policy
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def put_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:policy) || !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'policy' or 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]

          policy = arguments.delete(:policy) || ""

          method = "PUT"
          path = Utils.__pathify("_ilm", "policy", Utils.__escape(policy.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
