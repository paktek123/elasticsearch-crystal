module Elasticsearch
  module API
    module ML
      module Actions
        # Delete a calendar and its scheduled events
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_calendar(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          valid_params = [:calendar_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/calendars", calendar_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
