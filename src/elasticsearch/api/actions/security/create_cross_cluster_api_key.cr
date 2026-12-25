module Elasticsearch
  module API
    module Security
      module Actions
        # Create a cross-cluster API key (Elasticsearch 8.10+). *body* (name and access)
        # is required. The response contains secrets: do not log it
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-create-cross-cluster-api-key.html
        #
        def create_cross_cluster_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/cross_cluster/api_key", params, arguments[:body]?).body
        end
      end
    end
  end
end
