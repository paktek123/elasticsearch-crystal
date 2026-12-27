module Elasticsearch
  module API
    module ML
      module Actions
        # Get configuration information for calendars
        #
        # @option arguments [String] :calendar_id The calendar ID (optional; omit for all)
        # @option arguments [Hash] :body Optional `page` settings; sends a POST
        # @option arguments [Integer] :from Number of calendars to skip
        # @option arguments [Integer] :size Maximum number of calendars to return
        # @see https://www.elastic.co/docs/api/doc/elasticsearch/group/endpoint-ml
        #
        def get_calendars(arguments = {} of Symbol => String)
          calendar_id = arguments[:calendar_id]?.try { |id| Utils.__name_list(id, "calendar_id") } || ""
          valid_params = [:from, :size, :calendar_id]
          body = arguments[:body]?
          method = body ? "POST" : "GET"
          path = Utils.__pathify "_ml/calendars", calendar_id
          params = Utils.__validate_and_extract_params arguments.dup, valid_params, [:calendar_id]

          perform_request(method, path, params, body).body
        end
      end
    end
  end
end
