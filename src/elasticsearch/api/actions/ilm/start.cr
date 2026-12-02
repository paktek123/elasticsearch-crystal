module Elasticsearch
  module API
    module ILM
      module Actions
        # Start the ILM plugin
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/index-lifecycle-management-api.html
        #
        def start(arguments = {} of Symbol => String)
          valid_params = [:master_timeout, :timeout]

          method = "POST"
          path = Utils.__pathify("_ilm", "start")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
