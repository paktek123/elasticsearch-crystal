module Elasticsearch
  module API
    module Actions
      # Cancel a running reindex task (Elasticsearch 9.5+)
      #
      # @option arguments [String] :task_id The reindex task id, e.g. `node_id:task_number` (*Required*)
      # @option arguments [Boolean] :wait_for_completion Wait for the cancellation to complete (default: true)
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/master/docs-reindex.html
      #
      def cancel_reindex(arguments = {} of Symbol => String)
        task_id = arguments[:task_id]?.to_s
        if task_id.blank?
          raise ArgumentError.new("Required argument 'task_id' missing")
        end
        if task_id == "." || task_id == ".."
          raise ArgumentError.new("Argument 'task_id' must not be '.' or '..'")
        end

        valid_params = [:wait_for_completion]

        arguments = arguments.clone

        arguments.delete(:task_id)

        method = "POST"
        path = Utils.__pathify "_reindex", URI.encode_www_form(task_id, space_to_plus: false), "_cancel"
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
