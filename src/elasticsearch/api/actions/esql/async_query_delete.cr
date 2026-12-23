module Elasticsearch
  module API
    module Esql
      module Actions
        # Delete an async ES|QL query, cancelling it if it is still running (ES 8.13+)
        #
        # @option arguments [String] :id The async query id (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-apis.html
        #
        def async_query_delete(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol

          arguments = arguments.clone
          id = arguments.delete(:id)

          method = "DELETE"
          path = Utils.__pathify "_query/async", Utils.__path_segment(id, "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
