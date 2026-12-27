module Elasticsearch
  module API
    module Transform
      module Actions
        # Create a transform
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Hash] :body The transform definition: source, dest and pivot or latest (*Required*)
        # @option arguments [Boolean] :defer_validation Skip the deferrable validations
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-put-transform
        def put_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id) || arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'transform_id' or 'body' missing")
          end
          valid_params = [:defer_validation, :timeout]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")
          body = arguments.delete(:body)

          method = "PUT"
          path = Utils.__pathify("_transform", transform_id)
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
