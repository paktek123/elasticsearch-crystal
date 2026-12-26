module Elasticsearch
  module API
    module Security
      module Actions
        # Check which of the user profiles have all the privileges (Elasticsearch 8.3+).
        # *body* is required, with `uids` and `privileges`.
        # Needs a Standard or higher license before Elasticsearch 9.4.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-has-privileges-user-profile.html
        #
        def has_privileges_user_profile(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/profile/_has_privileges", params, arguments[:body]?).body
        end
      end
    end
  end
end
