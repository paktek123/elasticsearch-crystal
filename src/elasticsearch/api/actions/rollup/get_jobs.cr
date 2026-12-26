module Elasticsearch
  module API
    module Rollup
      module Actions
        # Return the configuration and status of rollup jobs
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String] :id Rollup job ID; omit (or `_all`) to return all jobs
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-get-job.html
        #
        def get_jobs(arguments = {} of Symbol => String)
          id = arguments[:id]?
          id = Utils.__path_segment(id, "id") unless id.nil?
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_rollup/job", id.to_s
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
