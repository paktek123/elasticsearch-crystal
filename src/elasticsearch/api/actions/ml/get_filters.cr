module Elasticsearch
  module API
    module ML
      module Actions
        # Get filters
        #
        # @option arguments [String] :filter_id The filter ID (optional; omit for all)
        # @option arguments [Integer] :from Number of filters to skip
        # @option arguments [Integer] :size Maximum number of filters to return
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_filters(arguments = {} of Symbol => String)
          filter_id = arguments[:filter_id]?.try { |id| Utils.__name_list(id, "filter_id") } || ""
          valid_params = [:from, :size, :filter_id]
          method = "GET"
          path = Utils.__pathify "_ml/filters", filter_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:filter_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
