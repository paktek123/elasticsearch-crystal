module Elasticsearch
  module API
    module ML
      module Actions
        # Get the scheduled events of a calendar
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @option arguments [Time] :end Only events that start before this time
        # @option arguments [Integer] :from Number of events to skip
        # @option arguments [String] :job_id Only events for this job (needs calendar ID `_all`)
        # @option arguments [Integer] :size Maximum number of events to return
        # @option arguments [Time] :start Only events that end after this time
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_calendar_events(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          valid_params = [:end, :from, :job_id, :size, :start, :calendar_id]
          method = "GET"
          path = Utils.__pathify "_ml/calendars", calendar_id, "events"
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
