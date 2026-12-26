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

          arguments = arguments.dup
          # Only an absent :id means an inline watch; a blank one is an error.
          id = arguments.has_key?(:id) ? Utils.__path_segment(arguments.delete(:id), "id") : ""
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_watcher", "watch", id, "_execute")
          params = Utils.__validate_and_extract_params arguments, valid_params

          # Triggers work, so never retried once sent
          perform_request(method, path, params, body, retry: false).body
        end
      end
    end
  end
end
