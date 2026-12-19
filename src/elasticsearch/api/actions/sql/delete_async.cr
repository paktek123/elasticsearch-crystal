module Elasticsearch
  module API
    module SQL
      module Actions
        # Delete an async SQL search or a stored synchronous search
        #
        # @option arguments [String] :id Async search ID (*Required*)
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-async-sql-search-api.html
        #
        def delete_async(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id) || arguments[:id].to_s.empty?
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_sql/async/delete", Utils.__path_segment(arguments[:id].to_s)
          params = Utils.__validate_and_extract_params arguments, valid_params, [:id]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
