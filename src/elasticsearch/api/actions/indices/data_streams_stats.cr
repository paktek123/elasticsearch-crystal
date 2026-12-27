module Elasticsearch
  module API
    module Indices
      module Actions
        # Get statistics for one or more data streams (all of them when no name is given).
        #
        # @example
        #
        #     client.indices.data_streams_stats name: 'logs-*'
        #
        # @option arguments [String] :name A comma-separated list of data streams to get stats for; wildcards are supported
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match (all, open, closed, hidden, none)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def data_streams_stats(arguments = {} of Symbol => String)
          arguments = arguments.dup

          if !arguments.has_key? :name
            arguments[:name] = ""
          end

          valid_params = [
            :expand_wildcards,
          ]

          method = "GET"
          path = Utils.__pathify "_data_stream", Utils.__encode_name_list(arguments[:name]), "_stats"
          params = Utils.__validate_and_extract_params arguments, valid_params, [:name]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
