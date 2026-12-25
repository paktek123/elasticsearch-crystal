module Elasticsearch
  module API
    module Security
      module Actions
        # Create or update a native user. The :body holds the password (required for a new
        # user), roles and so on: do not log it.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-put-user.html
        #
        def put_user(arguments = {} of Symbol => String)
          if !arguments.has_key?(:username)
            raise ArgumentError.new("Required argument 'username' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:refresh]
          method = "PUT"
          username = Utils.__path_segment(arguments[:username], "username")
          path = "_security/user/#{username}"
          params = Utils.__validate_and_extract_params arguments.reject(:username), valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
