module Elasticsearch
  module API
    module Security
      module Actions
        # Query native users (built-in users are not returned). Elasticsearch 8.14+.
        # The optional :body takes query, from, size, sort and search_after
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/security-api-query-user.html
        #
        def query_user(arguments = {} of Symbol => String)
          valid_params = [:with_profile_uid]
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?
          method = body ? "POST" : "GET"

          perform_request(method, "_security/_query/user", params, body).body
        end
      end
    end
  end
end
