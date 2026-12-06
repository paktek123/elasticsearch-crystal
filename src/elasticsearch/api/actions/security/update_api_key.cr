module Elasticsearch
  module API
    module Security
      module Actions
        # Update an API key (optional body with role_descriptors, metadata). *id* is required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api.html
        #
        def update_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [:refresh]
          method = "PUT"
          path = Utils.__pathify "_security/api_key", Utils.__escape(arguments[:id].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
