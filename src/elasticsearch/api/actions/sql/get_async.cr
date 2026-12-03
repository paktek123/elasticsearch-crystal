module Elasticsearch
  module API
    module SQL
      module Actions
        # Get the current status and available results of an async SQL search
        #
        # @option arguments [String] :id Async search ID (*Required*)
        # @option arguments [String] :delimiter Column delimiter for the csv format
        # @option arguments [String] :format Response format: csv, json, tsv, txt, yaml, cbor, smile
        # @option arguments [String] :keep_alive Retention period for the search and its results
        # @option arguments [Boolean] :keep_on_completion Whether to keep the results after completion
        # @option arguments [String] :wait_for_completion_timeout Time to wait for the search to finish
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/get-async-sql-search-api.html
        #
        def get_async(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [:delimiter, :keep_alive, :keep_on_completion, :wait_for_completion_timeout]
          method = "GET"
          path = Utils.__pathify "_sql/async", Utils.__escape(arguments[:id].as(String))
          params = Utils.__validate_and_extract_params arguments, valid_params, [:id]
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
