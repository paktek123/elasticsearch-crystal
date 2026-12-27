module Elasticsearch
  module API
    module Indices
      module Actions
        # Get data stream settings (Elasticsearch 9.1+).
        #
        # @option arguments [String | Array(String)] :name Data stream name(s) (*Required*)
        # @option arguments [Time] :master_timeout Timeout for connection to the master node
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/data-stream-apis.html
        #
        def get_data_stream_settings(arguments = {} of Symbol => String)
          arguments = arguments.dup

          name = Utils.__required_path_list(arguments[:name]?, "name")
          valid_params = [:master_timeout]

          method = "GET"
          path = Utils.__pathify "_data_stream", name, "_settings"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
