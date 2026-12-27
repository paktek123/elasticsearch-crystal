module Elasticsearch
  module API
    module ML
      module Actions
        # Start a data frame analytics job
        #
        # @option arguments [String] :id The data frame analytics job ID (*Required*)
        # @option arguments [Hash] :body The settings, such as `timeout` (optional)
        # @option arguments [Time] :timeout Time to wait for the job to start
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-data-frame
        #
        def start_data_frame_analytics(arguments = {} of Symbol => String)
          id = Utils.__path_segment(arguments[:id]?, "id")
          valid_params = [:timeout, :id]
          method = "POST"
          path = Utils.__pathify "_ml/data_frame/analytics", id, "_start"
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
