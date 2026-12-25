module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Return a query ruleset (Elasticsearch 8.10+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-query-ruleset.html
        #
        def get_ruleset(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "GET"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id)
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
