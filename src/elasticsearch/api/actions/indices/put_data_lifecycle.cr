module Elasticsearch
  module API
    module Indices
      module Actions
        # Update the data stream lifecycle of the specified data streams.
        #
        # @option arguments [List] :name Data stream names to update (*Required*)
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match
        # @option arguments [Time] :master_timeout Timeout for connection to master node
        # @option arguments [Time] :timeout Timeout for acknowledgement of the update
        # @option arguments [Hash] :body Lifecycle settings: data_retention, downsampling, enabled
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-streams-put-lifecycle.html
        #
        def put_data_lifecycle(arguments = {} of Symbol => String)
          arguments = arguments.dup

          name = Utils.__required_path_list(arguments[:name]?, "name")
          valid_params = [
            :expand_wildcards,
            :master_timeout,
            :timeout,
          ]

          method = "PUT"
          path = Utils.__pathify "_data_stream", name, "_lifecycle"

          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments.has_key?(:body) ? arguments[:body] : {} of String => String

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
