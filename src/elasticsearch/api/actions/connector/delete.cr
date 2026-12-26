module Elasticsearch
  module API
    module Connector
      module Actions
        # Delete a connector (Elasticsearch 8.12+, beta)
        #
        # Elasticsearch 9.x only marks the connector as deleted unless `:hard` is true.
        # Elasticsearch 8.x always deletes it permanently and rejects `:hard`. API keys,
        # ingest pipelines and data indices belonging to the connector are not removed.
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Boolean] :delete_sync_jobs Also delete its sync jobs (default: false)
        # @option arguments [Boolean] :hard Permanently delete the connector (default: false, 9.0+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-connector-api.html
        #
        def delete(arguments = {} of Symbol => String)
          valid_params = [:delete_sync_jobs, :hard]
          method = "DELETE"
          path = "_connector/#{connector_id(arguments)}"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
