module Elasticsearch
  module API
    module ML
      module Actions
        # Preview the data a datafeed would send to its job
        #
        # Give either `datafeed_id` or `body`. Sends POST when a body is given, GET otherwise.
        #
        # @option arguments [String] :datafeed_id The ID of an existing datafeed
        # @option arguments [Hash] :body The `datafeed_config` and `job_config` of a datafeed that does not exist yet
        # @option arguments [String] :start Start of the time range to preview
        # @option arguments [String] :end End of the time range to preview
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml-datafeed
        #
        def preview_datafeed(arguments = {} of Symbol => String)
          datafeed_id = arguments.has_key?(:datafeed_id) ? Utils.__path_segment(arguments[:datafeed_id]?, "datafeed_id") : ""
          body = arguments[:body]?
          if datafeed_id.empty? && body.nil?
            raise ArgumentError.new("Required argument 'datafeed_id' or 'body' missing")
          end
          valid_params = [:end, :start, :datafeed_id]
          method = body.nil? ? "GET" : "POST"
          path = Utils.__pathify "_ml/datafeeds", datafeed_id, "_preview"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:datafeed_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
