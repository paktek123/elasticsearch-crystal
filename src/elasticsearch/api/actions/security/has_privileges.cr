module Elasticsearch
  module API
    module Security
      module Actions
        # Check the privileges of the current user, or of *user*. *body* is required
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-has-privileges.html
        #
        def has_privileges(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          path = "_security/user/_has_privileges"
          if arguments.has_key?(:user)
            user = arguments[:user].to_s
            raise ArgumentError.new("Argument 'user' must not be blank") if user.blank?
            path = "_security/user/#{Utils.__encode_segment(user)}/_has_privileges"
          end
          valid_params = [] of Symbol
          # :user only builds the path
          params = Utils.__validate_and_extract_params arguments.reject(:user), valid_params

          perform_request("POST", path, params, arguments[:body]?).body
        end
      end
    end
  end
end
