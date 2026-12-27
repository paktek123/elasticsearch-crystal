module Elasticsearch
  module API
    module ML
      module Actions
        # Preview the features a data frame analytics job would use
        #
        # Give either `id` or `body`. Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :id The ID of an existing job
        # @option arguments [Hash] :body The configuration of a job that does not exist yet
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-data-frame
        #
        def preview_data_frame_analytics(arguments = {} of Symbol => String)
          id = arguments[:id]?.try { |id| Utils.__path_segment(id, "id") } || ""
          body = arguments[:body]?
          if id.empty? && body.nil?
            raise ArgumentError.new("Required argument 'id' or 'body' missing")
          end
          valid_params = [:id]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/data_frame/analytics", id, "_preview"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
