module Elasticsearch
  module API
    module Security
      module Actions
        # Get an OAuth2 access token. *body* (grant_type and credentials) is required.
        # The body and the response hold secrets: do not log them
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-token.html
        #
        def get_token(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/oauth2/token", params, arguments[:body]?).body
        end
      end
    end
  end
end
