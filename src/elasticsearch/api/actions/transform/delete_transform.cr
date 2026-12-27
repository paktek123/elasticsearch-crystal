module Elasticsearch
  module API
    module Transform
      module Actions
        # Delete a transform
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Boolean] :force Delete the transform even if it is not stopped
        # @option arguments [Boolean] :delete_dest_index Also delete the destination index
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-delete-transform
        def delete_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:force, :delete_dest_index, :timeout]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")

          method = "DELETE"
          path = Utils.__pathify("_transform", transform_id)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
