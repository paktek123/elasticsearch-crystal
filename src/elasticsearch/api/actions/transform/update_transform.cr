module Elasticsearch
  module API
    module Transform
      module Actions
        # Update some properties of a transform
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Hash] :body The properties to change (*Required*)
        # @option arguments [Boolean] :defer_validation Skip the deferrable validations
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-update-transform
        def update_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id) || arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'transform_id' or 'body' missing")
          end
          valid_params = [:defer_validation, :timeout]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_update")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
