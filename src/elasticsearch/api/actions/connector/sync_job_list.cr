module Elasticsearch
  module API
    module Connector
      module Actions
        # Return the connector sync jobs (Elasticsearch 8.12+, beta)
        #
        # @option arguments [Number] :from Starting offset (default: 0)
        # @option arguments [Number] :size Maximum number of results (default: 100)
        # @option arguments [String] :status Sync status to filter by, such as `pending` or `canceled`
        # @option arguments [String] :connector_id Connector whose sync jobs are returned
        # @option arguments [String, Array] :job_type Job types to filter by
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/list-connector-sync-jobs-api.html
        #
        def sync_job_list(arguments = {} of Symbol => String)
          valid_params = [:from, :size, :status, :connector_id, :job_type]
          method = "GET"
          path = "_connector/_sync_job"
          validated = Utils.__validate_and_extract_params arguments, valid_params
          # A separate hash: writing back would have to match the caller's value type.
          params = {} of Symbol => String
          validated.each { |key, value| params[key] = value.is_a?(Array) ? value.join(",") : value.to_s }
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
