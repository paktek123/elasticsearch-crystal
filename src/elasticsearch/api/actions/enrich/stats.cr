module Elasticsearch
  module API
    module Enrich
      module Actions
        # Return enrich coordinator statistics and the currently executing policies
        #
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/enrich-stats-api.html
        #
        def stats(arguments = {} of Symbol => String)
          valid_params = [
            :master_timeout,
          ]
          method = "GET"
          path = "_enrich/_stats"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
