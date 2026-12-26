module Elasticsearch
  module API
    module Ssl
      module Actions
        # Return information about the X.509 certificates used to encrypt communications in the cluster
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-ssl.html
        #
        def certificates(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = "_ssl/certificates"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
