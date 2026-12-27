module Elasticsearch
  module API
    module Indices
      module Actions
        # Get statistics about the data streams managed by a data stream lifecycle.
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-streams-get-lifecycle-stats.html
        #
        def get_data_lifecycle_stats(arguments = {} of Symbol => String)
          arguments = arguments.dup

          valid_params = [] of Symbol

          method = "GET"
          path = "_lifecycle/stats"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
