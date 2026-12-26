module Elasticsearch
  module API
    module Security
      module Actions
        # Apply the same update to several API keys (Elasticsearch 8.5+). *body* is required:
        # `ids`, plus optional `role_descriptors`, `metadata` and `expiration`
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-bulk-update-api-keys.html
        #
        def bulk_update_api_keys(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/api_key/_bulk_update", params, arguments[:body]?).body
        end
      end
    end
  end
end
