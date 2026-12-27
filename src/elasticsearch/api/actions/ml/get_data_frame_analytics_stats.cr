module Elasticsearch
  module API
    module ML
      module Actions
        # Get usage statistics for data frame analytics jobs
        #
        # @option arguments [String, Array] :id Job IDs, wildcards supported (optional; omit for all)
        # @option arguments [Boolean] :allow_no_match Do not fail when a wildcard matches nothing
        # @option arguments [Integer] :from Number of jobs to skip
        # @option arguments [Integer] :size Maximum number of jobs to return
        # @option arguments [Boolean] :verbose Return detailed statistics
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_data_frame_analytics_stats(arguments = {} of Symbol => String)
          id = arguments[:id]?.try { |id| Utils.__name_list(id, "id") } || ""
          valid_params = [:allow_no_match, :from, :size, :verbose, :id]
          method = "GET"
          path = Utils.__pathify "_ml/data_frame/analytics", id, "_stats"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
