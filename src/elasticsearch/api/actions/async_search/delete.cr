module Elasticsearch
  module API
    module AsyncSearch
      module Actions
        # Delete an async search (cancelling it if it is still running)
        #
        # @option arguments [String] :id The async search id (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/async-search.html
        #
        def delete(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end

          valid_params = [] of Symbol

          arguments = arguments.clone

          id = arguments.delete(:id)

          method = "DELETE"
          path = Utils.__pathify "_async_search", URI.encode_www_form(id.as(String), space_to_plus: false)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
