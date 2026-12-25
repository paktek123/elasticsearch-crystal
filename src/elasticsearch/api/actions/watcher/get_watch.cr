module Elasticsearch
  module API
    module Watcher
      module Actions
        # Get a watch
        #
        # @option arguments [String] :id The ID of the watch (*Required*)
        #
        # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/watcher-api-get-watch.html
        #
        def get_watch(arguments = {} of Symbol => String)
          if !arguments.has_key?(:id)
            raise ArgumentError.new("Required argument 'id' missing")
          end
          valid_params = [] of Symbol

          arguments = arguments.dup
          id = Utils.__path_segment(arguments.delete(:id), "id")
          method = "GET"
          path = Utils.__pathify("_watcher", "watch", id)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
