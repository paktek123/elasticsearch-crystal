module Elasticsearch
  module API
    module Connector
      module Actions
        # Update the last sync statistics of a connector (Elasticsearch 8.12+, experimental).
        # The Elasticsearch specification marks this API as private: it is meant for connector
        # services and may change without notice.
        #
        # @option arguments [String] :connector_id Connector ID (*Required*)
        # @option arguments [Hash] :body Sync statistics, such as `last_sync_status`,
        #   `last_synced` and `last_indexed_document_count` (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/update-connector-last-sync-api.html
        #
        def last_sync(arguments = {} of Symbol => String)
          if arguments[:body]?.nil?
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = "_connector/#{connector_id(arguments)}/_last_sync"
          params = Utils.__validate_and_extract_params arguments.reject(:connector_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
