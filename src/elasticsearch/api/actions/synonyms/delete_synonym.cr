module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Delete a synonym set that no index analyzer uses (Elasticsearch 8.10+)
        #
        # @option arguments [String] :id Synonym set ID (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def delete_synonym(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          method = "DELETE"
          path = Utils.__pathify "_synonyms", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
