module Elasticsearch
  module API
    module SearchApplication
      module Actions
        # Return the search applications (Elasticsearch 8.8+, beta)
        #
        # @option arguments [String] :q Query in the Lucene query string syntax
        # @option arguments [Number] :from Starting offset (default: 0)
        # @option arguments [Number] :size Maximum number of results
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/list-search-applications.html
        #
        def list(arguments = {} of Symbol => String)
          valid_params = [
            :q,
            :from,
            :size,
          ]
          method = "GET"
          path = "_application/search_application"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
