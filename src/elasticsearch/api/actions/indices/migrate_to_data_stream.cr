module Elasticsearch
  module API
    module Indices
      module Actions
        # Convert an existing index alias to a data stream.
        #
        # @example
        #
        #     client.indices.migrate_to_data_stream name: 'logs-app'
        #
        # @option arguments [String] :name The name of the alias to migrate (*Required*)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        # @option arguments [Time] :timeout Explicit operation timeout
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def migrate_to_data_stream(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          valid_params = [
            :master_timeout,
            :timeout,
          ]

          method = "POST"
          path = Utils.__pathify "_data_stream", "_migrate", Utils.__encode_name_list(arguments[:name])
          params = Utils.__validate_and_extract_params arguments, valid_params, [:name]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
