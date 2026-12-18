module Elasticsearch
  module API
    module Actions
      # Get the status of a reindex task (Elasticsearch 9.5+)
      #
      # @option arguments [String] :task_id The reindex task id, e.g. `node_id:task_number` (*Required*)
      # @option arguments [Boolean] :wait_for_completion Wait for the task to complete (default: false)
      # @option arguments [Time] :timeout How long to wait when waiting for completion (default: 30s)
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/master/docs-reindex.html
      #
      def get_reindex(arguments = {} of Symbol => String)
        task_id = arguments[:task_id]?.to_s
        if task_id.blank?
          raise ArgumentError.new("Required argument 'task_id' missing")
        end
        if task_id == "." || task_id == ".."
          raise ArgumentError.new("Argument 'task_id' must not be '.' or '..'")
        end

        valid_params = [
          :wait_for_completion,
          :timeout,
        ]

        arguments = arguments.clone

        arguments.delete(:task_id)

        method = "GET"
        path = Utils.__pathify "_reindex", URI.encode_www_form(task_id, space_to_plus: false)
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
