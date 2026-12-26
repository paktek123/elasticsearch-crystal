module Elasticsearch
  module API
    module Watcher
      module Actions
        # Deactivate an active watch
        #
        # @option arguments [String] :watch_id The ID of the watch (*Required*)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-deactivate-watch
        #
        def deactivate_watch(arguments = {} of Symbol => String)
          if !arguments.has_key?(:watch_id)
            raise ArgumentError.new("Required argument 'watch_id' missing")
          end
          valid_params = [] of Symbol

          arguments = arguments.dup
          watch_id = Utils.__path_segment(arguments.delete(:watch_id), "watch_id")

          method = "PUT"
          path = Utils.__pathify("_watcher", "watch", watch_id, "_deactivate")
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
