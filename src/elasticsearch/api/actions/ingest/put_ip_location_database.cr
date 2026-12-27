module Elasticsearch
  module API
    module Ingest
      module Actions
        # Create or update an IP location database configuration (Elasticsearch 8.16+)
        #
        # @option arguments [String] :id Database configuration ID (*Required*)
        # @option arguments [Hash] :body The database configuration (*Required*)
        # @option arguments [Time] :master_timeout Explicit operation timeout for connection to master node
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-ingest-put-ip-location-database
        #
        def put_ip_location_database(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :master_timeout,
            :timeout,
          ]
          method = "PUT"
          path = Utils.__pathify "_ingest/ip_location/database", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
