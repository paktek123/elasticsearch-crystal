module Elasticsearch
  module API
    module Watcher
      module Actions
        # Get the settings of the watcher index (.watches)
        #
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-get-settings
        #
        def get_settings(arguments = {} of Symbol => String)
          valid_params = [:master_timeout]

          arguments = arguments.dup

          method = "GET"
          path = Utils.__pathify("_watcher", "settings")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
