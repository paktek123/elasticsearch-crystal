module Elasticsearch
  module API
    module Tasks
      module Actions
        # Return information about a specific task
        #
        # @option arguments [String] :task_id Return the task with specified id (node_id:task_number)
        # @option arguments [Boolean] :wait_for_completion Wait for the matching tasks to complete (default: false)
        # @option arguments [Time] :timeout Explicit operation timeout
        # @option arguments [Boolean] :follow_relocations Follow the task if it was relocated to another node
        #
        # @see http://www.elastic.co/guide/en/elasticsearch/reference/master/tasks.html
        #
        def get(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :task_id)
          valid_params = [:wait_for_completion, :timeout, :follow_relocations]

          arguments = arguments.clone

          task_id = arguments.delete(:task_id) || ""

          method = "GET"
          path = Utils.__pathify "_tasks", Utils.__escape(task_id.as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
