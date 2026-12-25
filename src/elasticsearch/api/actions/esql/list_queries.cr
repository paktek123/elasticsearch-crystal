module Elasticsearch
  module API
    module Esql
      module Actions
        # List the running ES|QL queries, keyed by id under `queries` (ES 9.1+, experimental)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-esql-list-queries
        #
        def list_queries(arguments = {} of Symbol => String)
          method = "GET"
          path = "_query/queries"
          params = Utils.__validate_and_extract_params arguments, [] of Symbol

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
