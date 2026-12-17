module Elasticsearch
  module API
    module Security
      module Actions
        # Invalidate API keys (body with ids, name, owner, realm_name or username)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-invalidate-api-key.html
        #
        def invalidate_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = "_security/api_key"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
