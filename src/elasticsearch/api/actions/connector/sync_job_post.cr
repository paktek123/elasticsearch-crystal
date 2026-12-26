module Elasticsearch
  module API
    module Connector
      module Actions
        # Create a connector sync job (Elasticsearch 8.12+, beta).
        # The connector needs both `index_name` and `service_type` set.
        #
        # @option arguments [Hash] :body `id` of the connector, and optionally `job_type` (`full`, `incremental`
        #   or `access_control`) and `trigger_method` (`on_demand` or `scheduled`) (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/create-connector-sync-job-api.html
        #
        def sync_job_post(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = "_connector/_sync_job"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
