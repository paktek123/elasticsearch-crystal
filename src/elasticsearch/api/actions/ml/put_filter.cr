module Elasticsearch
  module API
    module ML
      module Actions
        # Create a filter (a list used by custom rules)
        #
        # @option arguments [String] :filter_id The filter ID (*Required*)
        # @option arguments [Hash] :body The `items` and optional `description` (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_filter(arguments = {} of Symbol => String)
          filter_id = Utils.__path_segment(arguments[:filter_id]?, "filter_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:filter_id]
          method = "PUT"
          path = Utils.__pathify "_ml/filters", filter_id
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:filter_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
