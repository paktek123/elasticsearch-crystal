module Elasticsearch
  module API
    module ML
      module Actions
        # Remove anomaly detection jobs from a calendar
        #
        # @option arguments [String] :calendar_id The calendar ID (*Required*)
        # @option arguments [String, Array] :job_id Job IDs or group names (*Required*)
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def delete_calendar_job(arguments = {} of Symbol => String)
          calendar_id = Utils.__path_segment(arguments[:calendar_id]?, "calendar_id")
          job_id = Utils.__name_list(arguments[:job_id]? || "", "job_id")
          valid_params = [:calendar_id, :job_id]
          method = "DELETE"
          path = Utils.__pathify "_ml/calendars", calendar_id, "jobs", job_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id, :job_id]

          perform_request(method, path, params, nil).body
        end
      end
    end
  end
end
