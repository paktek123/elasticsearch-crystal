module Elasticsearch
  module API
    module Rollup
      module Actions
        # Return the rollup capabilities of the jobs for an index pattern
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String] :id Index or index pattern that was rolled up; omit (or `_all`) for all jobs
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-get-rollup-caps.html
        #
        def get_rollup_caps(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          # Elasticsearch has no route without an id, so `_all` stands in for an omitted one.
          path = Utils.__pathify "_rollup/data", Utils.__path_segment(arguments[:id]? || "_all", "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
