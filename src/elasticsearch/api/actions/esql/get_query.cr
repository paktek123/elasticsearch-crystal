module Elasticsearch
  module API
    module Esql
      module Actions
        # Get information about a running ES|QL query (ES 9.1+, experimental)
        #
        # @option arguments [String] :id The query id (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-get-query
        #
        def get_query(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end

          arguments = arguments.clone
          id = arguments.delete(:id)

          method = "GET"
          path = Utils.__pathify "_query/queries", Utils.__path_segment(id, "id")
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
