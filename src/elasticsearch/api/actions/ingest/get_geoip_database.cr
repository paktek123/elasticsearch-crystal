module Elasticsearch
  module API
    module Ingest
      module Actions
        # Return GeoIP database configurations (Elasticsearch 8.15+)
        #
        # @option arguments [String | Array(String)] :id Database configuration ID(s), as a comma-separated String
        #                                          or an Array; omit to return all of them
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ingest-get-geoip-database
        #
        def get_geoip_database(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          id = arguments[:id]?
          id = Utils.__name_list(id, "id") unless id.nil?
          path = Utils.__pathify "_ingest/geoip/database", id.to_s
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
