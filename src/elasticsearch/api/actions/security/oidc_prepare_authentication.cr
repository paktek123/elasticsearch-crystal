module Elasticsearch
  module API
    module Security
      module Actions
        # Create an OpenID Connect authentication request as a redirect URL. *body*
        # (`realm` or `iss`, optionally `state`, `nonce` and `login_hint`) is required.
        # The response holds the `state` and `nonce` of the session: do not log it
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-oidc-prepare-authentication
        #
        def oidc_prepare_authentication(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/oidc/prepare", params, arguments[:body]?).body
        end
      end
    end
  end
end
