module Elasticsearch
  module API
    module Security
      module Actions
        # Disable a user
        #
        # :refresh is in the API specification, but Elasticsearch (7.17 to 9.6) rejects it
        # here with a 400 error, so leave it out.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-disable-user.html
        #
        def disable_user(arguments = {} of Symbol => String)
          if !arguments.has_key?(:username)
            raise ArgumentError.new("Required argument 'username' missing")
          end
          valid_params = [:refresh]
          method = "PUT"
          username = Utils.__path_segment(arguments[:username], "username")
          path = "_security/user/#{username}/_disable"
          params = Utils.__validate_and_extract_params arguments.reject(:username), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
