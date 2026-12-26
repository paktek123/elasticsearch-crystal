module Elasticsearch
  module API
    module Security
      module Actions
        # Suggest user profiles matching the optional *body* (`name`, `size`, `data`, `hint`)
        # (Elasticsearch 8.2+). Pass *data* (a String or an Array) here or in *body*, not both.
        # Needs a Standard or higher license before Elasticsearch 9.4.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-suggest-user-profile.html
        #
        def suggest_user_profiles(arguments = {} of Symbol => String)
          valid_params = [:data]
          # :body is not a query parameter and may hold an Array, so keep it out of the join
          query = arguments.reject(:body).transform_values { |v| v.is_a?(Array) ? v.join(",") : v }
          params = Utils.__validate_and_extract_params query, valid_params
          body = arguments[:body]?

          perform_request(body ? "POST" : "GET", "_security/profile/_suggest", params, body).body
        end
      end
    end
  end
end
