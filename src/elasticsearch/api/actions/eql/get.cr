module Elasticsearch
  module API
    module Eql
      module Actions
        # Get the current status and available results for an async EQL search or a stored synchronous EQL search
        #
        # @option arguments [String] :id Identifier for the search (*Required*)
        # @option arguments [Time] :keep_alive Period for which the search and its results are stored on the cluster
        # @option arguments [Time] :wait_for_completion_timeout Timeout duration to wait for the request to finish
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-async-eql-search-api.html
        #
        def get(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :id)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if arguments[:id].as(String).matches?(/[\/?#]|\A\.\.?\z/)
            raise ArgumentError.new("Invalid argument 'id'")
          end
          valid_params = [
            :keep_alive,
            :wait_for_completion_timeout,
          ]
          method = "GET"
          path = Utils.__pathify "_eql/search", URI.encode_www_form(arguments[:id].as(String), space_to_plus: false)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
