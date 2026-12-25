module Elasticsearch
  module API
    module Security
      module Actions
        # Get all users, or the ones named by :username (a String or an Array).
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-user.html
        #
        def get_user(arguments = {} of Symbol => String)
          valid_params = [:with_profile_uid]
          method = "GET"
          path = "_security/user"
          if arguments.has_key?(:username)
            path += "/#{Utils.__name_list(arguments[:username], "username")}"
          end
          params = Utils.__validate_and_extract_params arguments.reject(:username), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
