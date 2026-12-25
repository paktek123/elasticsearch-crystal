module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Delete one rule of a query ruleset (Elasticsearch 8.15+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        # @option arguments [String] :rule_id Rule ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-query-rule.html
        #
        def delete_rule(arguments = {} of Symbol => String)
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id), "_rule", query_rules_id(arguments, :rule_id)
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id, :rule_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
