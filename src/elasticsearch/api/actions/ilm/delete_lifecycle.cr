module Elasticsearch
  module API
    module ILM
      module Actions
        # Delete an index lifecycle policy
        #
        # @option arguments [String] :policy The name of the policy (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/ilm-delete-lifecycle.html
        #
        def delete_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:policy)
            raise ArgumentError.new("Required argument 'policy' missing")
          end
          valid_params = [:master_timeout, :timeout]

          policy = arguments.delete(:policy)
          # :ignore is not an Elasticsearch parameter and must not reach the query string
          arguments.delete(:ignore)

          method = "DELETE"
          path = Utils.__pathify("_ilm", "policy", Utils.__encode_segment(policy.as(String)))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
