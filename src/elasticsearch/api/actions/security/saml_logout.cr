module Elasticsearch
  module API
    module Security
      module Actions
        # Log out of a SAML session started here. *body* (`token` and optionally `refresh_token`)
        # is required. The body and the response hold secrets: do not log them
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-saml-logout
        #
        def saml_logout(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/saml/logout", params, arguments[:body]?).body
        end
      end
    end
  end
end
