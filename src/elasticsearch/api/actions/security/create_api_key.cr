module Elasticsearch
  module API
    module Security
      module Actions
        # Create an API key (the response contains secrets: do not log it)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-create-api-key.html
        #
        def create_api_key(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          method = "POST"
          path = "_security/api_key"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
