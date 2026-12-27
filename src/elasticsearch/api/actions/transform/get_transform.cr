module Elasticsearch
  module API
    module Transform
      module Actions
        # Get one, several or (without :transform_id) all transforms
        #
        # @option arguments [String,Array] :transform_id A transform ID, wildcard expression or list of them
        # @option arguments [Boolean] :allow_no_match Do not fail when nothing matches (default: true)
        # @option arguments [Number] :from Number of transforms to skip (default: 0)
        # @option arguments [Number] :size Maximum number of transforms to return (default: 100)
        # @option arguments [Boolean] :exclude_generated Omit the fields added when the transform was created
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-get-transform
        def get_transform(arguments = {} of Symbol => String)
          valid_params = [:allow_no_match, :from, :size, :exclude_generated]

          arguments = arguments.dup
          # Only an absent :transform_id means all transforms; a blank one is an error.
          transform_id = arguments.has_key?(:transform_id) ? Utils.__name_list(arguments.delete(:transform_id), "transform_id") : ""

          method = "GET"
          path = Utils.__pathify("_transform", transform_id)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
