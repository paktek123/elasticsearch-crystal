module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Delete one rule from a synonym set (Elasticsearch 8.10+)
        #
        # @option arguments [String] :set_id Synonym set ID (*Required*)
        # @option arguments [String] :rule_id Synonym rule ID (*Required*)
        # @option arguments [Boolean] :refresh Reload the search analyzers and wait for the change
        #                                      (default: true; Elasticsearch 9.1+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def delete_synonym_rule(arguments = {} of Symbol => String)
          if !arguments.has_key?(:set_id)
            raise ArgumentError.new("Required argument 'set_id' missing")
          end
          if !arguments.has_key?(:rule_id)
            raise ArgumentError.new("Required argument 'rule_id' missing")
          end
          valid_params = [
            :refresh,
          ]
          method = "DELETE"
          path = Utils.__pathify "_synonyms", Utils.__path_segment(arguments[:set_id], "set_id"),
            Utils.__path_segment(arguments[:rule_id], "rule_id")
          params = Utils.__validate_and_extract_params arguments.reject(:set_id, :rule_id), valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
