module Elasticsearch
  module API
    module Indices
      module Actions
        # Get the data stream lifecycle configuration of the specified data streams.
        #
        # @option arguments [List] :name Data stream names to retrieve (*Required*)
        # @option arguments [Boolean] :include_defaults Include default configuration in the response
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match
        # @option arguments [Time] :master_timeout Timeout for connection to master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-streams-get-lifecycle.html
        #
        def get_data_lifecycle(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [
            :include_defaults,
            :expand_wildcards,
            :master_timeout,
          ]

          method = "GET"
          path = Utils.__pathify "_data_stream", Utils.__escape(arguments[:name]), "_lifecycle"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
