module Elasticsearch
  module API
    module Security
      module Actions
        # Get security usage statistics for every node (Elasticsearch 9.2+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-get-stats.html
        #
        def get_stats(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request("GET", "_security/stats", params, nil).body
        end
      end
    end
  end
end
