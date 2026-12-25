module Elasticsearch
  module API
    module Security
      module Actions
        # Update a cross-cluster API key (Elasticsearch 8.10+). *id* and *body* are required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-update-cross-cluster-api-key.html
        #
        def update_cross_cluster_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          id = Utils.__path_segment(arguments[:id], "id")
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:id), valid_params

          perform_request("PUT", "_security/cross_cluster/api_key/#{id}", params, arguments[:body]?).body
        end
      end
    end
  end
end
