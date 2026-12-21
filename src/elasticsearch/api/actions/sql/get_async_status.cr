module Elasticsearch
  module API
    module SQL
      module Actions
        # Get the status of an async SQL search
        #
        # @option arguments [String] :id Async search ID (*Required*)
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-async-sql-search-status-api.html
        #
        def get_async_status(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id) || arguments[:id].to_s.empty?
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_sql/async/status", Utils.__path_segment(arguments[:id].to_s)
          params = Utils.__validate_and_extract_params arguments, valid_params, [:id]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
