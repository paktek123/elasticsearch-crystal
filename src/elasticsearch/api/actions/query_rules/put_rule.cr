module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Create or update one rule of a query ruleset (Elasticsearch 8.15+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        # @option arguments [String] :rule_id Rule ID (*Required*)
        # @option arguments [Hash] :body The rule: `type`, `criteria`, `actions` and optional `priority` (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/put-query-rule.html
        #
        def put_rule(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id), "_rule", query_rules_id(arguments, :rule_id)
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id, :rule_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
