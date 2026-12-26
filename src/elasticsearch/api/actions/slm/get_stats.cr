module Elasticsearch
  module API
    module SLM
      module Actions
        # Get statistics about the actions taken by snapshot lifecycle management
        #
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-get-stats.html
        #
        def get_stats(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          method = "GET"
          path = Utils.__pathify("_slm", "stats")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
