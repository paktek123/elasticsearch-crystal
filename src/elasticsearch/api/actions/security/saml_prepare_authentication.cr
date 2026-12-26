module Elasticsearch
  module API
    module Security
      module Actions
        # Create a SAML authentication request (`<AuthnRequest>`) as a redirect URL.
        # *body* (`realm` or `acs`, optionally `relay_state`) is required.
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-saml-prepare-authentication
        #
        def saml_prepare_authentication(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/saml/prepare", params, arguments[:body]?).body
        end
      end
    end
  end
end
