module Elasticsearch
  module API
    module SQL
      module Actions
        # Translate a SQL query into the equivalent Elasticsearch Query DSL search request
        #
        # @option arguments [Hash] :body Request body: query, fetch_size, filter, time_zone (*Required*)
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/sql-translate-api.html
        #
        def translate(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = "_sql/translate"
          params = Utils.__validate_and_extract_params arguments, valid_params, [:body]
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
