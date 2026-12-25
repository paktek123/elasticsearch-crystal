module Elasticsearch
  module API
    module Security
      module Actions
        # Get the privileges of the current user
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-user-privileges.html
        #
        def get_user_privileges(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/user/_privileges", params, nil).body
        end
      end
    end
  end
end
