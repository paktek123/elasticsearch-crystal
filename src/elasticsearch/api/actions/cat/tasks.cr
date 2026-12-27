module Elasticsearch
  module API
    module Cat
      module Actions
        # Return currently running tasks
        #
        # @option arguments [String] :format a short version of the Accept header, e.g. json, yaml
        # @option arguments [List] :actions A comma-separated list of actions that should be returned. Leave empty to return all.
        # @option arguments [Boolean] :detailed Return detailed task information (default: false)
        # @option arguments [List] :h Comma-separated list of column names to display
        # @option arguments [Boolean] :help Return help information
        # @option arguments [Boolean] :v Verbose mode. Display column headers
        # @option arguments [List] :s Comma-separated list of column names or column aliases to sort by
        # @option arguments [List] :nodes Unique node identifiers, used to limit the response
        # @option arguments [String] :parent_task_id The parent task identifier, used to limit the response
        # @option arguments [String] :bytes The unit used to display byte values (e.g. b, kb, mb, gb)
        # @option arguments [String] :time The unit used to display time values (e.g. ms, s, m, h)
        # @option arguments [Time] :timeout Period to wait for a response (default: 30s)
        # @option arguments [Boolean] :wait_for_completion Block until the task has completed (default: false)
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/tasks.html
        #
        def tasks(arguments = {} of Symbol => String)
          valid_params = [
            :format,
            :actions,
            :detailed,
            :h,
            :help,
            :v,
            :s,
            :bytes,
            :nodes,
            :parent_task_id,
            :time,
            :timeout,
            :wait_for_completion,
          ]
          method = "GET"
          path = "_cat/tasks"
          arguments = Utils.__sort_booleans(arguments)
          params = Utils.__validate_and_extract_params arguments, valid_params
          params[:h] = Utils.__listify(Utils.__list_names(params[:h], "h")) if params.has_key?(:h)
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
