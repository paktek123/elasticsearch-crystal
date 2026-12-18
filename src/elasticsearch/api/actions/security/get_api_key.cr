module Elasticsearch
  module API
    module Security
      module Actions
        # Get one or more API keys
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-api-key.html
        #
        def get_api_key(arguments = {} of Symbol => String)
          valid_params = [:id, :name, :owner, :realm_name, :username, :with_limited_by, :active_only, :with_profile_uid]
          method = "GET"
          path = "_security/api_key"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
