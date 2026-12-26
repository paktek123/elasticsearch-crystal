module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Return a synonym set (Elasticsearch 8.10+)
        #
        # @option arguments [String] :id Synonym set ID (*Required*)
        # @option arguments [Number] :from Offset of the first rule to return (default: 0)
        # @option arguments [Number] :size Maximum number of rules to return (default: 10)
        # @option arguments [String] :search_after Return the rules after this rule ID (Elasticsearch 9.5+;
        #   cannot be used with :from)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def get_synonym(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [
            :from,
            :size,
            :search_after,
          ]
          method = "GET"
          path = Utils.__pathify "_synonyms", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
