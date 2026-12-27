module Elasticsearch
  module API
    module Actions
      # Abort a particular scroll search and clear all the resources associated with it.
      #
      # The scroll IDs are always sent in the request body (`DELETE /_search/scroll`), never in
      # the URL path: the path form is deprecated since Elasticsearch 7.0 and would record live
      # scroll IDs in proxy and access logs.
      #
      # @example Clear scrolls using the request body
      #
      #     client.clear_scroll({:body => {"scroll_id" => ["id1", "id2"]}})
      #
      # @example Clear scrolls by ID (sent in the body)
      #
      #     client.clear_scroll({:scroll_id => ["id1", "id2"]})
      #
      # @example Clear all scroll search contexts
      #
      #     client.clear_scroll({:scroll_id => "_all"})
      #
      # @option arguments [Hash] :body The request body, e.g. `{"scroll_id" => ["id1", "id2"]}`
      # @option arguments [String | Array(String)] :scroll_id A scroll ID, a comma-separated list of
      #                                     scroll IDs or an array of them; use `_all` to clear all
      #                                     scroll search contexts. Required unless a `:body` is given.
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/clear-scroll-api.html
      #
      def clear_scroll(arguments = {} of Symbol => String)
        arguments = arguments.dup
        if !arguments.has_key?(:scroll_id) && !arguments.has_key?(:body)
          raise ArgumentError.new("Required argument 'scroll_id' or 'body' missing")
        end

        scroll_id = arguments.delete(:scroll_id)

        method = "DELETE"
        path = "_search/scroll"
        params = {} of String => String

        if scroll_id.nil?
          body = arguments[:body]
        else
          ids = case scroll_id
                when String        then scroll_id.split(",").map(&.strip).reject(&.empty?)
                when Array(String) then scroll_id
                else
                  raise ArgumentError.new("Argument 'scroll_id' must be a String or an Array(String)")
                end
          body = {"scroll_id" => ids}
        end

        perform_request(method, path, params, body).body
      end
    end
  end
end
