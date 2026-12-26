module Elasticsearch
  module API
    module Security
      module Actions
        # Create or update the profile of a user, on behalf of that user (Elasticsearch 8.2+).
        # *body* is required: a `grant_type` of `password` (with `username` and `password`) or
        # `access_token` (with `access_token`).
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-activate-user-profile.html
        #
        def activate_user_profile(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("POST", "_security/profile/_activate", params, arguments[:body]?).body
        end
      end
    end
  end
end
