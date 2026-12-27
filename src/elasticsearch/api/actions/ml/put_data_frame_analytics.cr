module Elasticsearch
  module API
    module ML
      module Actions
        # Create a data frame analytics job
        #
        # @option arguments [String] :id The data frame analytics job ID (*Required*)
        # @option arguments [Hash] :body The job configuration, such as `source`, `dest` and `analysis` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_data_frame_analytics(arguments = {} of Symbol => String)
          id = Utils.__path_segment(arguments[:id]?, "id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:id]
          method = "PUT"
          path = Utils.__pathify "_ml/data_frame/analytics", id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
