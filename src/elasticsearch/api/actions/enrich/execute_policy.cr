module Elasticsearch
  module API
    module Enrich
      module Actions
        # Create the enrich index for an existing enrich policy
        #
        # @option arguments [String] :name Policy name (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Boolean] :wait_for_completion Should the request block until the execution is complete (default: true)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/execute-enrich-policy-api.html
        #
        def execute_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [
            :master_timeout,
            :wait_for_completion,
          ]
          method = "PUT"
          path = Utils.__pathify "_enrich/policy", Utils.__path_segment(arguments[:name], "name"), "_execute"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          # Triggers work, so never retried once sent
          perform_request(method, path, params, body, retry: false).body
        end
      end
    end
  end
end
