module Elasticsearch
  module API
    module SearchApplication
      module Actions
        # Delete a search application and its alias; the indices are kept (Elasticsearch 8.8+, beta)
        #
        # @option arguments [String] :name Search application name (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/delete-search-application.html
        #
        def delete(arguments = {} of Symbol => String)
          if !arguments.has_key?(:name)
            raise ArgumentError.new("Required argument 'name' missing")
          end
          valid_params = [] of Symbol
          method = "DELETE"
          path = Utils.__pathify "_application/search_application", Utils.__path_segment(arguments[:name], "name")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
