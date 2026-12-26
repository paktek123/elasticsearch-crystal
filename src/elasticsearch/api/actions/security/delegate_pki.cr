module Elasticsearch
  module API
    module Security
      module Actions
        # Exchange an X.509 certificate chain for an access token, on behalf of a
        # trusted proxy that authenticated the client. *body* (`x509_certificate_chain`)
        # is required. Needs a PKI realm with delegation enabled. The response holds an
        # access token: do not log it
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-delegate-pki-authentication.html
        #
        def delegate_pki(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/delegate_pki", params, arguments[:body]?).body
        end
      end
    end
  end
end
