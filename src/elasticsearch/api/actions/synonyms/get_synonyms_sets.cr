module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Return a summary of all synonym sets (Elasticsearch 8.10+)
        #
        # @option arguments [Number] :from Offset of the first set to return (default: 0)
        # @option arguments [Number] :size Maximum number of sets to return (default: 10)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def get_synonyms_sets(arguments = {} of Symbol => String)
          valid_params = [
            :from,
            :size,
          ]
          method = "GET"
          path = "_synonyms"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
