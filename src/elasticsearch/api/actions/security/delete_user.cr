module Elasticsearch
  module API
    module Security
      module Actions
        # Delete a native user
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-delete-user.html
        #
        def delete_user(arguments = {} of Symbol => String)
          if !arguments.has_key?(:username)
            raise ArgumentError.new("Required argument 'username' missing")
          end
          valid_params = [:refresh]
          method = "DELETE"
          username = Utils.__path_segment(arguments[:username], "username")
          path = "_security/user/#{username}"
          params = Utils.__validate_and_extract_params arguments.reject(:username), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
