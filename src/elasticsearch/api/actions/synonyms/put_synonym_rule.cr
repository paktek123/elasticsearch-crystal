module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Create or replace one rule in a synonym set (Elasticsearch 8.10+)
        #
        # @option arguments [String] :set_id Synonym set ID (*Required*)
        # @option arguments [String] :rule_id Synonym rule ID (*Required*)
        # @option arguments [Hash] :body The rule, with `synonyms` in Solr format (*Required*)
        # @option arguments [Boolean] :refresh Reload the search analyzers and wait for the change
        #                                      (default: true; Elasticsearch 9.1+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def put_synonym_rule(arguments = {} of Symbol => String)
          if !arguments.has_key?(:set_id)
            raise ArgumentError.new("Required argument 'set_id' missing")
          end
          if !arguments.has_key?(:rule_id)
            raise ArgumentError.new("Required argument 'rule_id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :refresh,
          ]
          method = "PUT"
          path = Utils.__pathify "_synonyms", Utils.__path_segment(arguments[:set_id], "set_id"),
            Utils.__path_segment(arguments[:rule_id], "rule_id")
          params = Utils.__validate_and_extract_params arguments.reject(:set_id, :rule_id), valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
