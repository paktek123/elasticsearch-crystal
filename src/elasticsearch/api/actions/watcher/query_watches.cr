module Elasticsearch
  module API
    module Watcher
      module Actions
        # Search the stored watches
        #
        # @option arguments [Hash] :body Optional search: from, size, query, sort and search_after
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-query-watches
        #
        def query_watches(arguments = {} of Symbol => String)
          valid_params = [] of Symbol

          arguments = arguments.dup
          body = arguments.delete(:body)

          method = "POST"
          path = Utils.__pathify("_watcher", "_query", "watches")
          params = Utils.__validate_and_extract_params arguments, valid_params

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
