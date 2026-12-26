module Elasticsearch
  module API
    module Rollup
      module Actions
        # Stop a started rollup job
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String] :id Rollup job ID (*Required*)
        # @option arguments [Boolean] :wait_for_completion Block until the job has stopped (default: false)
        # @option arguments [Time] :timeout How long to wait when `wait_for_completion` is true (default: 30s)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-stop-job.html
        #
        def stop_job(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [
            :timeout,
            :wait_for_completion,
          ]
          method = "POST"
          path = Utils.__pathify "_rollup/job", Utils.__path_segment(arguments[:id], "id"), "_stop"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
