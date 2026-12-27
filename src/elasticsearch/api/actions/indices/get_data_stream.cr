module Elasticsearch
  module API
    module Indices
      module Actions
        # Get information about one or more data streams (all of them when no name is given).
        #
        # @example
        #
        #     client.indices.get_data_stream name: 'logs-*'
        #
        # @option arguments [String] :name A comma-separated list of data streams to get; wildcards are supported
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match (all, open, closed, hidden, none)
        # @option arguments [Boolean] :include_defaults Return all relevant default configurations for the data stream (default: false)
        # @option arguments [Time] :master_timeout Specify timeout for connection to master
        # @option arguments [Boolean] :verbose Whether the maximum timestamp for each data stream should be calculated and returned (default: false)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def get_data_stream(arguments = {} of Symbol => String)
          arguments = arguments.dup

          if !arguments.has_key? :name
            arguments[:name] = ""
          end

          valid_params = [
            :expand_wildcards,
            :include_defaults,
            :master_timeout,
            :verbose,
          ]

          method = "GET"
          path = Utils.__pathify "_data_stream", Utils.__encode_name_list(arguments[:name])
          params = Utils.__validate_and_extract_params arguments, valid_params, [:name]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
