module Elasticsearch
  module API
    module Indices
      module Actions
        # Delete one or more data streams and their backing indices.
        #
        # @example
        #
        #     client.indices.delete_data_stream name: 'logs-app'
        #
        # @option arguments [String] :name A comma-separated list of data streams to delete; wildcards are supported (*Required*)
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match (all, open, closed, hidden, none)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def delete_data_stream(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          valid_params = [
            :expand_wildcards,
            :master_timeout,
          ]

          method = "DELETE"
          path = Utils.__pathify "_data_stream", Utils.__encode_name_list(arguments[:name])
          params = Utils.__validate_and_extract_params arguments, valid_params, [:name]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
