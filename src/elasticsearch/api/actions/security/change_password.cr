module Elasticsearch
  module API
    module Security
      module Actions
        # Change the password of :username, or of the current user when it is omitted.
        # The :body holds the new password: do not log it.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-change-password.html
        #
        def change_password(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          method = "PUT"
          path = "_security/user/_password"
          # A blank :username raises rather than falling back to the current user
          if arguments.has_key?(:username)
            username = Utils.__path_segment(arguments[:username], "username")
            path = "_security/user/#{username}/_password"
          end
          params = Utils.__validate_and_extract_params arguments.reject(:username), valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
