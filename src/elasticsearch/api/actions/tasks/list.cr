module Elasticsearch
  module API
    module Tasks
      module Actions
        # Return the list of tasks
        #
        # @option arguments [List] :nodes A comma-separated list of node IDs or names to limit the returned
        #                                   information; use `_local` to return information from the node
        #                                   you're connecting to, leave empty to get information from all nodes
        # @option arguments [List] :actions A comma-separated list of actions that should be returned.
        #                                   Leave empty to return all.
        # @option arguments [Boolean] :detailed Return detailed task information (default: false)
        # @option arguments [String] :parent_task_id Return tasks with specified parent task id (node_id:task_number)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [String] :group_by Group tasks by nodes or parent/child relationships
        #                                      Options: nodes, parents
        # @option arguments [Boolean] :wait_for_completion Wait for the matching tasks to complete (default: false)
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/tasks-list.html
        #
        def list(arguments = {} of Symbol => String)
          valid_params = [
            :actions,
            :detailed,
            :nodes,
            :parent_task_id,
            :group_by,
            :timeout,
            :wait_for_completion,
          ]

          # `node_id` is a common param and would be dropped silently, listing every node
          if arguments.has_key?(:node_id)
            raise ArgumentError.new("URL parameter 'node_id' is not supported, use 'nodes'")
          end

          method = "GET"
          path = "_tasks"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
