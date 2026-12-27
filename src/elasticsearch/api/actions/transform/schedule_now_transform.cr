module Elasticsearch
  module API
    module Transform
      module Actions
        # Process new data now instead of waiting for the next scheduled run (Elasticsearch 8.7+)
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Time] :timeout Period to wait for a response
        # @option arguments [Boolean] :defer Delay the check for new data by the transform's sync delay (Elasticsearch 9.4+)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-schedule-now-transform
        def schedule_now_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:timeout, :defer]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_schedule_now")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
