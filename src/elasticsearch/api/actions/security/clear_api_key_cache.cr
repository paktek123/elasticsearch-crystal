module Elasticsearch
  module API
    module Security
      module Actions
        # Evict API keys from the API key cache. *ids* is required
        # (an ID, comma-separated String or Array of IDs, or `*` for all)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-clear-api-key-cache.html
        #
        def clear_api_key_cache(arguments = {} of Symbol => String)
          ids = Utils.__required_name_list(arguments[:ids]?, "ids")
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:ids), valid_params

          perform_request("POST", "_security/api_key/#{ids}/_clear_cache", params, nil).body
        end
      end
    end
  end
end
