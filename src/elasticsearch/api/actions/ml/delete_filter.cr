module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a filter
        #
        # @option arguments [String] :filter_id The filter ID (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_filter(arguments = {} of Symbol => String)
          filter_id = Utils.__path_segment(arguments[:filter_id]?, "filter_id")
          valid_params = [:filter_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/filters", filter_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:filter_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
