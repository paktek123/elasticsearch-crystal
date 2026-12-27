module Elasticsearch
  module API
    module Ingest
      module Actions
        # Delete IP location database configurations (Elasticsearch 8.16+)
        #
        # @option arguments [String | Array(String)] :id Database configuration ID(s), as a comma-separated String
        #                                          or an Array (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ingest-delete-ip-location-database
        #
        def delete_ip_location_database(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
          ]
          method = "DELETE"
          path = Utils.__pathify "_ingest/ip_location/database", Utils.__name_list(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
