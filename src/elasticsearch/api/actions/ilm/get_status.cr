module Elasticsearch
  module API
    module ILM
      module Actions
        # Get the current ILM operation mode (RUNNING, STOPPING, STOPPED)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def get_status(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          method = "GET"
          path = Utils.__pathify("_ilm", "status")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
