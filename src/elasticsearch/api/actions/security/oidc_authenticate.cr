module Elasticsearch
  module API
    module Security
      module Actions
        # Exchange an OpenID Connect authentication response for access and refresh tokens.
        # *body* (`redirect_uri`, `state`, `nonce` and optionally `realm`) is required.
        # The body and the response hold secrets: do not log them
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-oidc-authenticate
        #
        def oidc_authenticate(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/oidc/authenticate", params, arguments[:body]?).body
        end
      end
    end
  end
end
