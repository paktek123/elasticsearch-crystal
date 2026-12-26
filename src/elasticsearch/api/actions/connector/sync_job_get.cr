module Elasticsearch
  module API
    module Connector
      module Actions
        # Return a connector sync job (Elasticsearch 8.12+, beta)
        #
        # @option arguments [String] :connector_sync_job_id Sync job ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-connector-sync-job-api.html
        #
        def sync_job_get(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = "_connector/_sync_job/#{sync_job_id(arguments)}"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_sync_job_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
