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
          id = arguments[:id]?
          id = Utils.__path_segment(id, "id") unless id.nil?
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_rollup/data", id.to_s
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
