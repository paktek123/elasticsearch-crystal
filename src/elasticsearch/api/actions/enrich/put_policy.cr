module Elasticsearch
  module API
    module Enrich
      module Actions
        # Create an enrich policy
        #
        # @option arguments [String] :name Policy name (*Required*)
        # @option arguments [Hash] :body The policy: a `match`, `geo_match` or `range` definition (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/put-enrich-policy-api.html
        #
        def put_policy(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :master_timeout,
          ]
          method = "PUT"
          path = Utils.__pathify "_enrich/policy", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
