module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Delete a query ruleset and its rules (Elasticsearch 8.10+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-query-ruleset.html
        #
        def delete_ruleset(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id)
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
