module Elasticsearch
  module API
    module Security
      module Actions
        # Authenticate the current credentials and return the user
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api.html
        #
        def authenticate(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = "_security/_authenticate"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
