module Elasticsearch
  module API
    module Connector
      module Actions
        # Set the error of a sync job and its status to `error` (Elasticsearch 8.12+, experimental).
        # The job must be `in_progress` or `canceling`.
        #
        # @option arguments [String] :connector_sync_job_id Sync job ID (*Required*)
        # @option arguments [Hash] :body `error` message (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/set-connector-sync-job-error-api.html
        #
        def sync_job_error(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = "_connector/_sync_job/#{sync_job_id(arguments)}/_error"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_sync_job_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
