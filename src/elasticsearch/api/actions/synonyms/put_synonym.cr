module Elasticsearch
  module API
    module Synonyms
      module Actions
        # Create or replace a synonym set (Elasticsearch 8.10+)
        #
        # @option arguments [String] :id Synonym set ID (*Required*)
        # @option arguments [Hash] :body The definition, with the `synonyms_set` rules (*Required*)
        # @option arguments [Boolean] :refresh Reload the search analyzers and wait for the new synonyms
        #                                      (default: true; Elasticsearch 9.1+)
        # @option arguments [Boolean] :append Add the rules to the existing set, overwriting matching rule IDs,
        #                                     instead of replacing it (default: false; Elasticsearch 9.5+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/synonyms-apis.html
        #
        def put_synonym(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [
            :refresh,
            :append,
          ]
          method = "PUT"
          path = Utils.__pathify "_synonyms", Utils.__path_segment(arguments[:id], "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
