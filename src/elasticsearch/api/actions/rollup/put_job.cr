module Elasticsearch
  module API
    module Rollup
      module Actions
        # Create a rollup job
        #
        # Deprecated since Elasticsearch 8.11: rollups are replaced by downsampling
        # (see `indices.downsample`).
        #
        # @option arguments [String] :id Rollup job ID (*Required*)
        # @option arguments [Hash] :body The job configuration (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/rollup-put-job.html
        #
        def put_job(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = Utils.__pathify "_rollup/job", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
