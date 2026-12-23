module Elasticsearch
  module API
    module Esql
      module Actions
        # Stop an async ES|QL query and return the results so far (ES 8.18+)
        #
        # @option arguments [String] :id The async query id (*Required*)
        # @option arguments [Boolean] :drop_null_columns Drop columns that are entirely null
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/esql-apis.html
        #
        def async_query_stop(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [
            :drop_null_columns,
          ]

          arguments = arguments.clone
          id = arguments.delete(:id)

          method = "POST"
          path = Utils.__pathify "_query/async", Utils.__path_segment(id, "id"), "stop"
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
