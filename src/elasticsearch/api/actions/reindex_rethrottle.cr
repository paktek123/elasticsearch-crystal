module Elasticsearch
  module API
    module Actions
      # Change the number of requests per second for a running reindex task.
      #
      # @example
      #
      #     client.reindex_rethrottle({:task_id => "node:123", :requests_per_second => "-1"})
      #
      # @option arguments [String] :task_id The task id to rethrottle (*Required*)
      # @option arguments [Number] :requests_per_second The throttle to set on this request in floating sub-requests per second. -1 means set no throttle. (*Required*)
      # @option arguments [String] :group_by Group the tasks in the response by nodes, parents or none
      #                                     (not supported on Elasticsearch Serverless)
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/docs-reindex.html
      #
      def reindex_rethrottle(arguments = {} of Symbol => String)
        if !arguments.has_key?(:task_id)
          raise ArgumentError.new("Required argument 'task_id' missing")
        end
        if !arguments.has_key?(:requests_per_second)
          raise ArgumentError.new("Required argument 'requests_per_second' missing")
        end

        valid_params = [:group_by, :requests_per_second]

        arguments = arguments.clone

        task_id = arguments.delete(:task_id)

        method = "POST"
        path = Utils.__pathify "_reindex", Utils.__path_segment(task_id.as(String)), "_rethrottle"
        params = Utils.__validate_and_extract_params arguments, valid_params
        body = nil

        perform_request(method, path, params, body).body
      end
    end
  end
end
