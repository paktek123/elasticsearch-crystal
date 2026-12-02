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
      # @see https://www.elastic.co/guide/en/elasticsearch/reference/current/search-terms-enum.html
      #
      def terms_enum(arguments = {} of Symbol => String)
        raise ArgumentError.new("Required argument 'index' missing") unless arguments.has_key?(:index)
        raise ArgumentError.new("Required argument 'body' missing") unless arguments.has_key?(:body)

        method = "POST"
        path = Utils.__pathify(Utils.__listify(arguments[:index].as(String)), "_terms_enum")
        body = arguments[:body]

        perform_request(method, path, {} of Symbol => String, body).body
      end
    end
  end
end
