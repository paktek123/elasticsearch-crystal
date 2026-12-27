module Elasticsearch
  module API
    module Security
      module Actions
        # Evict users from the user cache of *realms* (required: a name, comma-separated String
        # or Array of names, or `*` for all). *usernames* (a String or Array) limits the eviction
        # to those users.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-clear-cache.html
        #
        def clear_cached_realms(arguments = {} of Symbol => String)
          realms = Utils.__required_name_list(arguments[:realms]?, "realms")
          valid_params = [:usernames]
          query = arguments.reject(:realms).transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          params = Utils.__validate_and_extract_params query, valid_params

          perform_request("POST", "_security/realm/#{realms}/_clear_cache", params, nil).body
        end
      end
    end
  end
end
