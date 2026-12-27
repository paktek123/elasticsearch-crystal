module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a data frame analytics job
        #
        # @option arguments [String] :id The data frame analytics job ID (*Required*)
        # @option arguments [Boolean] :force Delete the job even if it is running
        # @option arguments [Time] :timeout Time to wait for the deletion
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_data_frame_analytics(arguments = {} of Symbol => String)
          id = Utils.__path_segment(arguments[:id]?, "id")
          valid_params = [:force, :timeout, :id]
          method = "DELETE"
          path = Utils.__pathify "_ml/data_frame/analytics", id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
