module Elasticsearch
  module API
    module Transform
      module Actions
        # Reset a stopped transform, removing its checkpoints and state (Elasticsearch 8.1+)
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Boolean] :force Reset the transform even if it is not stopped
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-reset-transform
        def reset_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:force, :timeout]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_reset")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
