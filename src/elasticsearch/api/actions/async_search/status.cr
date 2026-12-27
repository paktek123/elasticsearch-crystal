module Elasticsearch
  module API
    module AsyncSearch
      module Actions
        # Retrieve the status of an async search without fetching its results
        #
        # @option arguments [String] :id The async search id (*Required*)
        # @option arguments [Time] :keep_alive Extend the stored search's lifetime
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/async-search.html
        #
        def status(arguments = {} of Symbol => String)
          Utils.__check_path_arguments(arguments, :id)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end

          valid_params = [:keep_alive]

          arguments = arguments.clone

          id = arguments.delete(:id)

          method = "GET"
          path = Utils.__pathify "_async_search/status", Utils.__path_segment(id, "id")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
