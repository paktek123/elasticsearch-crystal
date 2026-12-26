module Elasticsearch
  module API
    module Security
      module Actions
        # Get one or several (Array or comma-separated String) user profiles by *uid*
        # (Elasticsearch 8.2+). *data* (a String or an Array) selects which parts of the profile
        # `data` to return; `*` returns all of it.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-user-profile.html
        #
        def get_user_profile(arguments = {} of Symbol => String)
          if !arguments.has_key?(:uid)
            raise ArgumentError.new("Required argument 'uid' missing")
          end
          uids = Utils.__name_list(arguments[:uid], "uid", wildcards: false)
          valid_params = [:data]
          query = arguments.reject(:uid).transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          params = Utils.__validate_and_extract_params query, valid_params

          perform_request("GET", "_security/profile/#{uids}", params, nil).body
        end
      end
    end
  end
end
