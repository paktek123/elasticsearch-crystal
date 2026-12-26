module Elasticsearch
  module API
    module Watcher
      module Actions
        # Acknowledge the actions of a watch, which throttles them until its condition is false again
        #
        # @option arguments [String] :watch_id The ID of the watch (*Required*)
        # @option arguments [String,Array] :action_id One action ID or a list of them (all actions when omitted)
        #
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/operation/operation-watcher-ack-watch
        #
        def ack_watch(arguments = {} of Symbol => String)
          if !arguments.has_key?(:watch_id)
            raise ArgumentError.new("Required argument 'watch_id' missing")
          end
          valid_params = [] of Symbol

          arguments = arguments.dup
          watch_id = Utils.__path_segment(arguments.delete(:watch_id), "watch_id")
          # Only an absent :action_id means all actions; a blank one is an error.
          action_id = arguments.has_key?(:action_id) ? Utils.__name_list(arguments.delete(:action_id), "action_id") : ""

          method = "PUT"
          path = Utils.__pathify("_watcher", "watch", watch_id, "_ack", action_id)
          params = Utils.__validate_and_extract_params arguments, valid_params
          body = nil

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
