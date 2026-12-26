module Elasticsearch
  module API
    module Security
      module Actions
        # Query roles. Built-in roles and roles defined in files are not returned. Elasticsearch 8.15+.
        # The optional :body takes query, from, size, sort and search_after
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-query-role.html
        #
        def query_role(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?
          method = body ? "POST" : "GET"

          perform_request(method, "_security/_query/role", params, body).body
        end
      end
    end
  end
end
