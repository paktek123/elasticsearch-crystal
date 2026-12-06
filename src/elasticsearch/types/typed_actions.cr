require "./responses"

module Elasticsearch
  module API
    module Actions
      # Typed, opt-in variants of the core actions. The existing methods and
      # their return types are unchanged; these re-parse the JSON body into
      # `Elasticsearch::Types` structs.
      #
      #     resp = client.search_as(Book, {:index => "books", :body => {"query" => {"match_all" => {} of String => String}}})
      #     resp.hits.hits.first.source.try &.title

      def search_as(type : T.class, arguments = {} of Symbol => String) forall T
        Types::SearchResponse(T).from_json(search(arguments).to_s)
      end

      def get_as(type : T.class, arguments = {} of Symbol => String) forall T
        Types::GetResponse(T).from_json(get(arguments).to_s)
      end

      def index_as(arguments = {} of Symbol => String)
        Types::IndexResponse.from_json(index(arguments).to_s)
      end

      def count_as(arguments = {} of Symbol => String)
        Types::CountResponse.from_json(count(arguments).to_s)
      end

      def bulk_as(arguments = {} of Symbol => String)
        Types::BulkResponse.from_json(bulk(arguments).to_s)
      end
    end
  end
end
