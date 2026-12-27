module Elasticsearch
  module API
    module Security
      module Actions
        # Evict roles from the native role cache. *name* is required
        # (a name, comma-separated String or Array of names, or `*` for all)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-clear-role-cache.html
        #
        def clear_cached_roles(arguments = {} of Symbol => String)
          name = Utils.__required_name_list(arguments[:name]?, "name")
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments.reject(:name), valid_params

          perform_request("POST", "_security/role/#{name}/_clear_cache", params, nil).body
        end
      end
    end
  end
end
