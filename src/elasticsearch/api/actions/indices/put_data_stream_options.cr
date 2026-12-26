module Elasticsearch
  module API
    module Indices
      module Actions
        # Update data stream options (Elasticsearch 8.19+).
        #
        # @option arguments [String | Array(String)] :name Data stream name(s) (*Required*)
        # @option arguments [String] :expand_wildcards Type of data streams that wildcard patterns can match (all, open, closed, hidden, none)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        # @option arguments [Time] :timeout Timeout for acknowledgement of the request
        # @option arguments [Hash] :body Options: failure_store (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def put_data_stream_options(arguments = {} of Symbol => String)
          arguments = arguments.dup

          name = Utils.__required_path_list(arguments[:name]?, "name")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:expand_wildcards, :master_timeout, :timeout]

          method = "PUT"
          path = Utils.__pathify "_data_stream", name, "_options"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
