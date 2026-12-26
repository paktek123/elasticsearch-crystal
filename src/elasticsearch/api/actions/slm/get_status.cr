module Elasticsearch
  module API
    module SLM
      module Actions
        # Get the current SLM operation mode (RUNNING, STOPPING, STOPPED)
        #
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/slm-api-get-status.html
        #
        def get_status(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          method = "GET"
          path = Utils.__pathify("_slm", "status")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
