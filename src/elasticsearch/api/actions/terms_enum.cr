module Elasticsearch
  module API
    module Actions
      # Discover terms that match a partial string in an index (autocomplete).
      # Available in Elasticsearch 7.14+.
      #
      # @example
      #
      #     client.terms_enum({:index => "myindex", :body => {"field" => "tags", "string" => "ki"}})
      #
      # @option arguments [List] :index A comma-separated list of indices (required)
      # @option arguments [Hash] :body Required body with `field` and optionally `string`, `size`,
      #                                `timeout`, `case_insensitive`, `index_filter`, `search_after`
      #
      # Note: the HTTP layer only sends query parameters on GET requests, so this is always a
      # GET (which Elasticsearch accepts with a body); that keeps the common parameters
      # (`pretty`, `human`, `filter_path`, ...) working.
      #
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-terms-enum.html
      #
      def terms_enum(arguments = {} of Symbol => String)
        raise ArgumentError.new("Required argument 'index' missing") unless arguments.has_key?(:index)
        raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)

        args = arguments.dup
        path = Utils.__pathify(Utils.__listify(Utils.__list_argument(args[:index])), "_terms_enum")
        body = args[:body]

        # No API-specific query params; only the common ones (filter_path, pretty, human, ...).
        validated = Utils.__validate_and_extract_params args, [] of Symbol
        validated.delete(:body)
        validated.delete(:index)

        params = {} of Symbol => String
        validated.each { |key, value| params[key] = value.to_s }

        method = "GET"

        perform_request(method, path, params, body).body
      end
    end
  end
end
