module Elasticsearch
  module API
    module Security
      module Actions
        # List the cluster and index privileges known to this version of Elasticsearch
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-builtin-privileges.html
        #
        def get_builtin_privileges(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/privilege/_builtin", params, nil).body
        end
      end
    end
  end
end
