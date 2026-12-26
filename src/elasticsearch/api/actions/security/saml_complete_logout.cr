module Elasticsearch
  module API
    module Security
      module Actions
        # Verify the SAML `<LogoutResponse>` from the identity provider. *body* (`realm`, `ids`
        # and `query_string` or `content`) is required. Do not log it
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-saml-complete-logout
        #
        def saml_complete_logout(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/saml/complete_logout", params, arguments[:body]?).body
        end
      end
    end
  end
end
