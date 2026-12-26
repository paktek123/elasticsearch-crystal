module Elasticsearch
  module API
    module Security
      module Actions
        # Get the user-configurable settings of the security indices, keyed by
        # `security`, `security-profile` and `security-tokens`
        #
        # @option arguments [String] :master_timeout Timeout for the connection to the master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-settings.html
        #
        def get_settings(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/settings", params, nil).body
        end
      end
    end
  end
end
