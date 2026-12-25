module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Return a summary of the query rulesets (Elasticsearch 8.10+)
        #
        # @option arguments [Number] :from Offset of the first result (default: 0)
        # @option arguments [Number] :size Maximum number of results (default: 100)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/list-query-rulesets.html
        #
        def list_rulesets(arguments = {} of Symbol => String)
          valid_params = [:from, :size]
          method = "GET"
          path = "_query_rules"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
