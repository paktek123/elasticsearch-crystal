module Elasticsearch
  module API
    module ML
      module Actions
        # Create a calendar
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @option arguments [Hash] :body Optional `description` and `job_ids`
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def put_calendar(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          valid_params = [:calendar_id]
          method = "PUT"
          path = Utils.__pathify "_ml/calendars", calendar_id
          body = arguments[:body]?
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
