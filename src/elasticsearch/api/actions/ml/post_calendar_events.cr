module Elasticsearch
  module API
    module ML
      module Actions
        # Add scheduled events to a calendar
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @option arguments [Hash] :body The `events` to add (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def post_calendar_events(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          if !arguments.has_key?(:body)
            raise ArgumentError.new("Required argument 'body' missing")
          end
          valid_params = [:calendar_id]
          method = "POST"
          path = Utils.__pathify "_ml/calendars", calendar_id, "events"
          body = arguments[:body]
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
