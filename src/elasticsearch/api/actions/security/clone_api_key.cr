module Elasticsearch
  module API
    module Security
      module Actions
        # Create a copy of an API key with a new ID. Experimental; needs
        # Elasticsearch 9.4+. *body* is required: `api_key` (the credentials of the key
        # to clone) and optionally `name`, `expiration` and `metadata`.
        # The body and the response hold secrets: do not log them
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-security-clone-api-key
        #
        def clone_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/api_key/clone", params, arguments[:body]?).body
        end
      end
    end
  end
end
