module Elasticsearch
  module API
    module Indices
      module Actions
        # Promote a replicated data stream (from cross-cluster replication) to a regular data stream.
        #
        # @example
        #
        #     client.indices.promote_data_stream name: 'logs-app'
        #
        # @option arguments [String] :name The name of the data stream to promote (*Required*)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def promote_data_stream(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :name)
          arguments = arguments.dup

          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end

          valid_params = [
            :master_timeout,
          ]

          method = "POST"
          path = Utils.__pathify "_data_stream", "_promote", Utils.__encode_name_list(arguments[:name])
          params = Utils.__validate_and_extract_params arguments, valid_params, [:name]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
