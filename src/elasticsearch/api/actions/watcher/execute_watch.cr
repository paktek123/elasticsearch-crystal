module Elasticsearch
  module API
    module Watcher
      module Actions
        # Execute a stored watch (by :id), or a watch given inline in :body
        #
        # @option arguments [String] :id The ID of the watch (omit to execute an inline watch)
        # @option arguments [Hash] :body Execution settings, or the inline watch
        # @option arguments [Boolean] :debug Include debug information in the watch record
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/watcher-api-execute-watch.html
        #
        def execute_watch(arguments = {} of Symbol => String)
          valid_params = [:debug]

          id = arguments.delete(:id) || ""
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_watcher", "watch", Utils.__encode_segment(id.as(String)), "_execute")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
