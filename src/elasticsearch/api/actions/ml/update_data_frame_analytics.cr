module Elasticsearch
  module API
    module ML
      module Actions
        # Update a data frame analytics job
        #
        # @option arguments [String] :id The data frame analytics job ID (*Required*)
        # @option arguments [Hash] :body The settings to change, such as `description` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def update_data_frame_analytics(arguments = {} of Symbol => String)
          id = Utils.__path_segment(arguments[:id]?, "id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:id]
          method = "POST"
          path = Utils.__pathify "_ml/data_frame/analytics", id, "_update"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
