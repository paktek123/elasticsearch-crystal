module Elasticsearch
  module API
    module Connector
      module Actions
        # Return the connectors (Elasticsearch 8.12+, beta)
        #
        # @option arguments [Number] :from Starting offset (default: 0)
        # @option arguments [Number] :size Maximum number of results (default: 100)
        # @option arguments [String, Array] :index_name Index names to filter by
        # @option arguments [String, Array] :connector_name Connector names to filter by
        # @option arguments [String, Array] :service_type Service types to filter by
        # @option arguments [String] :query Wildcard query matched against name, description and index name
        # @option arguments [Boolean] :include_deleted Include soft-deleted connectors (default: false, 9.0+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/list-connector-api.html
        #
        def list(arguments = {} of Symbol => String)
          valid_params = [
            :from,
            :size,
            :index_name,
            :connector_name,
            :service_type,
            :query,
            :include_deleted,
          ]
          method = "GET"
          path = "_connector"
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
