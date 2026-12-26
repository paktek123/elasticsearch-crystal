module Elasticsearch
  module API
    module Watcher
      module Actions
        # Start the watcher service
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-start
        #
        def start(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          arguments = arguments.dup

          method = "POST"
          path = Utils.__pathify("_watcher", "_start")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
