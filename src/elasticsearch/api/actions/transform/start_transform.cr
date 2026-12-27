module Elasticsearch
  module API
    module Transform
      module Actions
        # Start a transform
        #
        # @option arguments [String] :transform_id The transform ID (*Required*)
        # @option arguments [Time] :timeout Period to wait for a response
        # @option arguments [String] :from Only transform data changed after this time, continuous transforms only
        # @option arguments [Time] :initial_delay One-time shorter sync delay until the first document is processed, continuous transforms only (Elasticsearch 9.6+)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-start-transform
        def start_transform(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:timeout, :from, :initial_delay]

          arguments = arguments.dup
          transform_id = Utils.__path_segment(arguments.delete(:transform_id), "transform_id")

          method = "POST"
          path = Utils.__pathify("_transform", transform_id, "_start")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
