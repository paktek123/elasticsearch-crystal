module Elasticsearch
  module API
    module Security
      module Actions
        # Invalidate the tokens of an OpenID Connect session. *body* (`token` and optionally
        # `refresh_token`) is required. Do not log it
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-oidc-logout
        #
        def oidc_logout(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/oidc/logout", params, arguments[:body]?).body
        end
      end
    end
  end
end
