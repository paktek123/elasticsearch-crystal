module Elasticsearch
  module API
    module Actions
      # Close a point in time (PIT), freeing the resources associated with it.
      #
      # @example Close a PIT
      #
      #     client.close_point_in_time({:body => {"id" => pit_id}})
      #
      # @option arguments [Hash] :body The request body containing the PIT `id` (required)
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/point-in-time-api.html
      #
      def close_point_in_time(arguments = {} of Symbol => String)
        if !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'body' missing")
        end

        method = "DELETE"
        path = "_pit"
        params = {} of String => String
        body = arguments[:body]

        perform_request(method, path, params, body).body
      end
    end
  end
end
