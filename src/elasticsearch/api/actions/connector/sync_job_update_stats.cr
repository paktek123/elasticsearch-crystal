module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the statistics of a sync job (Elasticsearch 8.12+, experimental).
        # Meant for connector services.
        #
        # @option arguments [String] :connector_sync_job_id Sync job ID (*Required*)
        # @option arguments [Hash] :body `deleted_document_count`, `indexed_document_count` and
        #   `indexed_document_volume` (MiB), and optionally `total_document_count`, `last_seen`
        #   and `metadata` (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/set-connector-sync-job-stats-api.html
        #
        def sync_job_update_stats(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = "_connector/_sync_job/#{sync_job_id(arguments)}/_stats"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_sync_job_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
