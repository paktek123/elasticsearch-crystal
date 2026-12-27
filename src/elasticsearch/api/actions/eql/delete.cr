module Elasticsearch
  module API
    module Eql
      module Actions
        # Delete an async EQL search or a stored synchronous EQL search
        #
        # @option arguments [String] :id Identifier for the search (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-async-eql-search-api.html
        #
        def delete(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :id)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          if arguments[:id].as(String).matches?(/[\/?#]|\A\.\.?\z/)
            raise ArgumentError.new("Invalid argument 'id'")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_eql/search", URI.encode_www_form(arguments[:id].as(String), space_to_plus: false)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
