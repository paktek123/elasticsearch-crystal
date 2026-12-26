module Elasticsearch
  module API
    module Security
      module Actions
        # Update the `labels` and `data` of a user profile (Elasticsearch 8.2+).
        # *uid* and *body* are required.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-update-user-profile-data.html
        #
        def update_user_profile_data(arguments = {} of Symbol => String)
          uid = Utils.__path_segment(arguments[:uid]?, "uid")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:if_seq_no, :if_primary_term, :refresh]
          params = Utils.__validate_and_extract_params arguments.reject(:uid), valid_params

          perform_request("PUT", "_security/profile/#{uid}/_data", params, arguments[:body]?).body
        end
      end
    end
  end
end
