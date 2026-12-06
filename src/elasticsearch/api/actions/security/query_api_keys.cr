module Elasticsearch
  module API
    module Security
      module Actions
        # Query API keys (optional body with query, from, size, sort)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api.html
        #
        def query_api_keys(arguments = {} of Symbol => String)
          valid_params = [:with_limited_by, :with_profile_uid, :typed_keys]
          method = "POST"
          path = "_security/_query/api_key"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
