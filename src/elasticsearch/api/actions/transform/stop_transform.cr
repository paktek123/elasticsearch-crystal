module Elasticsearch
  module API
    module Transform
      module Actions
        # Stop a transform
        #
        # @option arguments [String] :transform_id A transform ID, wildcard expression or `_all` (*Required*)
        # @option arguments [Boolean] :allow_no_match Do not fail when nothing matches (default: true)
        # @option arguments [Boolean] :force Stop a failed transform
        # @option arguments [Time] :timeout Period to wait for a response
        # @option arguments [Boolean] :wait_for_checkpoint Stop after the current checkpoint completes
        # @option arguments [Boolean] :wait_for_completion Return only once the transform has stopped
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-stop-transform
        def stop_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:allow_no_match, :force, :timeout, :wait_for_checkpoint, :wait_for_completion]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_stop")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
