module Elasticsearch
  module API
    module Indices
      module Actions
        # Atomically add or remove backing indices of data streams.
        #
        # @example
        #
        #     client.indices.modify_data_stream body: {"actions" => [{"remove_backing_index" => {"data_stream" => "logs-app", "index" => ".ds-logs-app-2024.01.01-000001"}}]}
        #
        # @option arguments [Hash] :body The actions to perform (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def modify_data_stream(arguments = {} of Symbol => String)
          arguments = arguments.dup

          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end

          valid_params = [] of Symbol

          method = "POST"
          path = "_data_stream/_modify"
          body = arguments.delete(:body)
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
