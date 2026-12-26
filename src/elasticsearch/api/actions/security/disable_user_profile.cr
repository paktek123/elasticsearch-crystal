module Elasticsearch
  module API
    module Security
      module Actions
        # Disable a user profile, so that it is hidden from profile suggestions
        # (Elasticsearch 8.2+). *uid* is required.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-disable-user-profile.html
        #
        def disable_user_profile(arguments = {} of Symbol => String)
          uid = Utils.__path_segment(arguments[:uid]?, "uid")
          valid_params = [:refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:uid), valid_params

          perform_request("PUT", "_security/profile/#{uid}/_disable", params, nil).body
        end
      end
    end
  end
end
