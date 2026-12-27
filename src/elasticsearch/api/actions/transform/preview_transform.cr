module Elasticsearch
  module API
    module Transform
      module Actions
        # Preview the results of an existing transform (by :transform_id), or of one given in :body
        #
        # @option arguments [String] :transform_id The transform to preview (omit when giving :body)
        # @option arguments [Hash] :body The transform definition (omit when giving :transform_id)
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-preview-transform
        def preview_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id) && arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'transform_id' or 'body' missing")
          end
          valid_params = [:timeout]

          arguments = arguments.dup
          transform_id = arguments.has_key?(:transform_id) ? Utils.__path_segment(arguments.delete(:transform_id), "transform_id") : ""
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_preview")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
