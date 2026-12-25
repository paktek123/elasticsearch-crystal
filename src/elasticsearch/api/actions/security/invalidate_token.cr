module Elasticsearch
  module API
    module Security
      module Actions
        # Invalidate access or refresh tokens. *body* (token, refresh_token, realm_name
        # or username) is required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-invalidate-token.html
        #
        def invalidate_token(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("DELETE", "_security/oauth2/token", params, arguments[:body]?).body
        end
      end
    end
  end
end
