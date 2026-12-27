module Elasticsearch
  module API
    module Security
      module Actions
        # Evict application privileges from the native privilege cache. *application* is required
        # (a name, comma-separated String or Array of names, or `*` for all)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-clear-privilege-cache.html
        #
        def clear_cached_privileges(arguments = {} of Symbol => String)
          application = Utils.__required_name_list(arguments[:application]?, "application")
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:application), valid_params

          perform_request("POST", "_security/privilege/#{application}/_clear_cache", params, nil).body
        end
      end
    end
  end
end
