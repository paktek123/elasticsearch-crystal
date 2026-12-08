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
        if !arguments.has_key?(:task_id)
          raise ArgumentError.new("Required argument 'task_id' missing")
        end

        valid_params = [
          :wait_for_completion,
          :timeout,
        ]

        arguments = arguments.clone

        task_id = arguments.delete(:task_id)

        method = "GET"
        path = Utils.__pathify "_reindex", URI.encode_path_segment(task_id.to_s)
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
