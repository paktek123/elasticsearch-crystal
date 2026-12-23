module Elasticsearch
  module API
    module Esql
      module Actions
        # Get the status and results of an async ES|QL query (ES 8.13+)
        #
        # @option arguments [String] :id The async query id (*Required*)
        # @option arguments [String] :format Response format: json (default), csv, tsv, txt
        # @option arguments [Boolean] :drop_null_columns Drop columns that are entirely null
        # @option arguments [Time] :keep_alive Extend how long the query and its results are stored
        # @option arguments [Time] :wait_for_completion_timeout How long to wait for complete results
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-apis.html
        #
        def async_query_get(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [
            :drop_null_columns,
            :format,
            :keep_alive,
            :wait_for_completion_timeout,
          ]

          arguments = arguments.clone
          id = arguments.delete(:id)

          method = "GET"
          path = Utils.__pathify "_query/async", Utils.__path_segment(id, "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
