module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Return the rules of a ruleset that match the given criteria (Elasticsearch 8.16+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        # @option arguments [Hash] :body The `match_criteria` (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/test-query-ruleset.html
        #
        def test(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id), "_test"
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
