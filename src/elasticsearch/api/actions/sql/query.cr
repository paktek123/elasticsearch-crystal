module Elasticsearch
  module API
    module SQL
      module Actions
        # Execute a SQL query. Formats other than json (csv, tsv, txt, yaml, cbor, smile) return the raw response body as a String.
        #
        # @option arguments [String] :format Response format: csv, json, tsv, txt, yaml, cbor, smile
        # @option arguments [String] :delimiter Column delimiter; applies only to format=csv
        # @option arguments [Hash] :body Request body: query, params, fetch_size, cursor, filter, time_zone,
        #                                wait_for_completion_timeout, keep_on_completion, keep_alive, ... (*Required*)
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/sql-search-api.html
        #
        def query(arguments = {} of Symbol => String)
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:format, :delimiter]
          method = "POST"
          path = "_sql"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments, valid_params, [:body]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
