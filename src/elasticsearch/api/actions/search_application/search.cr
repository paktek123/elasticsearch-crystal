module Elasticsearch
  module API
    module SearchApplication
      module Actions
        # Search with the search application's template (Elasticsearch 8.8+, beta)
        #
        # @option arguments [String] :name Search application name (*Required*)
        # @option arguments [Hash] :body `params` overriding the template defaults
        # @option arguments [Boolean] :typed_keys Prefix aggregation names with their types (Elasticsearch 8.14+)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-application-search.html
        #
        def search(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [
            :typed_keys,
          ]
          method = "POST"
          path = Utils.__pathify "_application/search_application", Utils.__path_segment(arguments[:name], "name"), "_search"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
