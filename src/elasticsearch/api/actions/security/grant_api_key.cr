module Elasticsearch
  module API
    module Security
      module Actions
        # Create an API key on behalf of another user (Elasticsearch 7.9+). *body* is required:
        # a `grant_type`, that user's credentials and the `api_key` to create.
        # The body and the response hold secrets: do not log them
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-grant-api-key.html
        #
        def grant_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/api_key/grant", params, arguments[:body]?).body
        end
      end
    end
  end
end
