module Elasticsearch
  module API
    module Transform
      module Actions
        # Get usage statistics for one or several transforms
        #
        # @option arguments [String,Array] :transform_id A transform ID, wildcard expression, `_all` or list of them (*Required*)
        # @option arguments [Boolean] :allow_no_match Do not fail when nothing matches (default: true)
        # @option arguments [Boolean] :basic Return only basic statistics
        # @option arguments [Number] :from Number of transforms to skip (default: 0)
        # @option arguments [Number] :size Maximum number of transforms to return (default: 100)
        # @option arguments [Time] :timeout Period to wait for a response
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-transform-get-transform-stats
        def get_transform_stats(arguments = {} of Symbol => String)
          if !arguments.has_key?(:transform_id)
            raise ArgumentError.new("Required argument 'transform_id' missing")
          end
          valid_params = [:allow_no_match, :basic, :from, :size, :timeout]

          arguments = arguments.dup
          transform_id = Utils.__name_list(arguments.delete(:transform_id), "transform_id")

          method = "GET"
          path = Utils.__pathify("_transform", transform_id, "_stats")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
