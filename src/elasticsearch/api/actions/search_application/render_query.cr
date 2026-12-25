module Elasticsearch
  module API
    module SearchApplication
      module Actions
        # Return the query a search would run, without running it (Elasticsearch 8.9+, experimental)
        #
        # @option arguments [String] :name Search application name (*Required*)
        # @option arguments [Hash] :body `params` overriding the template defaults
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-application-render-query.html
        #
        def render_query(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = Utils.__pathify "_application/search_application", Utils.__path_segment(arguments[:name], "name"), "_render_query"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = arguments[:body]?

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
