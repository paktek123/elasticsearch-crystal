module Elasticsearch
  module API
    module Security
      module Actions
        # Get the settings a new node needs to join a cluster with auto-configured
        # security (Elasticsearch 8.0+). The response holds private keys: do not log it
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-node-enrollment.html
        #
        def enroll_node(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/enroll/node", params, nil).body
        end
      end
    end
  end
end
