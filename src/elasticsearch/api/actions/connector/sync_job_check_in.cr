module Elasticsearch
  module API
    module Connector
      module Actions
        # Set the `last_seen` timestamp of a sync job to now (Elasticsearch 8.12+, experimental)
        #
        # @option arguments [String] :connector_sync_job_id Sync job ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/check-in-connector-sync-job-api.html
        #
        def sync_job_check_in(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "PUT"
          path = "_connector/_sync_job/#{sync_job_id(arguments)}/_check_in"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_sync_job_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
