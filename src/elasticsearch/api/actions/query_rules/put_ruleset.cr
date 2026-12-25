module Elasticsearch
  module API
    module QueryRules
      module Actions
        # Create a query ruleset, or replace it including all its rules (Elasticsearch 8.10+)
        #
        # @option arguments [String] :ruleset_id Ruleset ID (*Required*)
        # @option arguments [Hash] :body The `rules` (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/put-query-ruleset.html
        #
        def put_ruleset(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "PUT"
          path = Utils.__pathify "_query_rules", query_rules_id(arguments, :ruleset_id)
          params = Utils.__validate_and_extract_params arguments.reject(:ruleset_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
