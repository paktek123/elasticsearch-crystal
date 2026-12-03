module Elasticsearch
  module API
    module SQL
      module Actions
        # Clear the cursor of a SQL search that is no longer needed
        #
        # @option arguments [Hash] :body Request body: {"cursor" => "..."} (*Required*)
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/clear-sql-cursor-api.html
        #
        def clear_cursor(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [] of Symbol
          method = "POST"
          path = "_sql/close"
          params = Utils.__validate_and_extract_params arguments, valid_params, [:body]
          body = arguments[:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
