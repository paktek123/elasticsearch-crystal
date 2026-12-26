module Elasticsearch
  module API
    module Security
      module Actions
        # Invalidate the session named by a SAML `<LogoutRequest>` from the identity provider.
        # *body* (`query_string` and `realm` or `acs`) is required. Do not log it
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-saml-invalidate
        #
        def saml_invalidate(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/saml/invalidate", params, arguments[:body]?).body
        end
      end
    end
  end
end
