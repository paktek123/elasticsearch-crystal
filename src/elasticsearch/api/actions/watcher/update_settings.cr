module Elasticsearch
  module API
    module Watcher
      module Actions
        # Update the settings of the watcher index (.watches)
        #
        # @option arguments [Hash] :body The index settings to change (*Required*)
        # @option arguments [Time] :master_timeout Period to wait for a connection to the master node
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-update-settings
        #
        def update_settings(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:master_timeout, :timeout]

          arguments = arguments.dup
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_watcher", "settings")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
