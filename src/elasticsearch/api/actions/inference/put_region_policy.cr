module Elasticsearch
  module API
    module Inference
      module Actions
        # Create or update the inference region policy (Elasticsearch 9.5+)
        #
        # @option arguments [Hash] :body The policy: {"region_policy" => ...} (*Required*)
        # @option arguments [Boolean] :force Apply the policy even if it denies access to inference
        #   endpoints that ingest pipelines or indices are using
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-inference
        #
        def put_region_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :force,
          ]
          method = "PUT"
          path = "_inference/_region_policy"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
