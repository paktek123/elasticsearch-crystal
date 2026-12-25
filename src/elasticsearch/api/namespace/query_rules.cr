module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Return a required id as an encoded path segment
        private def query_rules_id(arguments, name : Symbol) : String
          value = arguments[name]?.to_s
          raise ArgumentError.new("Required argument '#{name}' missing") if value.blank?
          Utils.__path_segment(value)
        end
      end

      # Client for the "query_rules" namespace (includes the {QueryRules::Actions} methods).
      # Needs an Enterprise or trial license (Platinum before Elasticsearch 8.15).
      #
      # See https://www.elastic.co/guide/en/elasticsearch/reference/current/query-rules-apis.html
      class QueryRulesClient < Common::Client
        include QueryRules::Actions
      end
    end
  end
end
