module Elasticsearch
  module API
    module Rollup
      module Actions
        # Delete a rollup job; the job must be stopped first
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String] :id Rollup job ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-delete-job.html
        #
        def delete_job(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_rollup/job", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
