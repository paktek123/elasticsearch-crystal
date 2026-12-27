module Elasticsearch
  module API
    module Tasks
      module Actions
        # Cancel a specific task
        #
        # @option arguments [Number] :task_id Cancel the task with specified id
        # @option arguments [List] :nodes A comma-separated list of node IDs or names to limit the cancellation;
        #                                 leave empty for all nodes
        # @option arguments [List] :actions A comma-separated list of actions that should be returned.
        #                                   Leave empty to return all.
        # @option arguments [String] :parent_task_id Cancel tasks with specified parent task id (node_id:task_number)
        # @option arguments [Boolean] :wait_for_completion Wait until the tasks have stopped (default: false)
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/tasks-cancel.html
        #
        def cancel(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :task_id)
          valid_params = [
            :actions,
            :nodes,
            :parent_task_id,
            :wait_for_completion,
          ]

          # `node_id` is a common param and would be dropped silently, cancelling on every node
          if arguments.has_key?(:node_id)
            raise ArgumentError.new("URL parameter 'node_id' is not supported, use 'nodes'")
          end

          arguments = arguments.clone

          task_id = arguments.delete(:task_id) || ""

          method = "POST"
          path = Utils.__pathify("_tasks", Utils.__escape(task_id.as(String)), "_cancel")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
