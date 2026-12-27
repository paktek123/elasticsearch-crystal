module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a scheduled event from a calendar
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @option arguments [String] :event_id The event ID (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_calendar_event(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          event_id = Utils.__path_segment(arguments[:event_id]?, "event_id")
          valid_params = [:calendar_id, :event_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/calendars", calendar_id, "events", event_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id, :event_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
