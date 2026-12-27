require "./decoding"
require "./responses"

module Elasticsearch
  module API
    # :nodoc:
    module TypedParsing
      # Re-serializes the parsed body (`JSON::Any`) and deserializes it into
      # `klass`. Non-JSON bodies and Elasticsearch error bodies raise a clear
      # `ArgumentError` instead of an obscure `JSON::SerializableError`.
      private def __typed(klass, body)
        raise ArgumentError.new("expected JSON response, got #{body.bytesize} bytes of text (the typed methods need the JSON format)") if body.is_a?(String)
        if (h = body.as_h?) && (error = h["error"]?)
          if (e = error.as_h?)
            raise ArgumentError.new("Elasticsearch error: #{e["type"]?} #{e["reason"]?}".strip)
          else
            raise ArgumentError.new("Elasticsearch error: #{error.to_s[0, 200]}")
          end
        end
        Types::Decoding.decode(klass, body.to_json)
      end
    end

    module Actions
      include TypedParsing

      # Typed, opt-in variants of the core actions. The existing methods and
      # their return types are unchanged; these re-parse the JSON body into
      # `Elasticsearch::Types` structs.
      #
      #     resp = client.search_as(Book, {:index => "books", :body => {"query" => {"match_all" => {} of String => String}}})
      #     resp.hits.hits.first.source.try &.title

      def search_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::SearchResponse(T), search(arguments))
      end

      def get_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::GetResponse(T), get(arguments))
      end

      def index_as(arguments = {} of Symbol => String)
        __typed(Types::IndexResponse, index(arguments))
      end

      def update_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::UpdateResponse(T), update(arguments))
      end

      def delete_as(arguments = {} of Symbol => String)
        __typed(Types::DeleteResponse, delete(arguments))
      end

      def mget_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::MgetResponse(T), mget(arguments))
      end

      def delete_by_query_as(arguments = {} of Symbol => String)
        __typed(Types::ByQueryResponse, delete_by_query(arguments))
      end

      def update_by_query_as(arguments = {} of Symbol => String)
        __typed(Types::ByQueryResponse, update_by_query(arguments))
      end

      def count_as(arguments = {} of Symbol => String)
        __typed(Types::CountResponse, count(arguments))
      end

      def bulk_as(arguments = {} of Symbol => String)
        __typed(Types::BulkResponse, bulk(arguments))
      end

      # Each item of `responses` is a `Types::SearchResponse(T)` or, for a search
      # that failed, a `Types::MsearchError`.
      def msearch_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::MsearchResponse(T), msearch(arguments))
      end

      # A scroll page is a search response; pass its `scroll_id` to the next call.
      def scroll_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::SearchResponse(T), scroll(arguments))
      end

      def field_caps_as(arguments = {} of Symbol => String)
        __typed(Types::FieldCapsResponse, field_caps(arguments))
      end

      def search_template_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::SearchResponse(T), search_template(arguments))
      end

      # Items are as in `msearch_as`.
      def msearch_template_as(type : T.class, arguments = {} of Symbol => String) forall T
        __typed(Types::MsearchResponse(T), msearch_template(arguments))
      end

      # With `wait_for_completion=false` only `task` is set.
      def reindex_as(arguments = {} of Symbol => String)
        __typed(Types::ByQueryResponse, reindex(arguments))
      end
    end

    module AsyncSearch
      module Actions
        include TypedParsing

        def submit_as(type : T.class, arguments = {} of Symbol => String) forall T
          __typed(Types::AsyncSearchResponse(T), submit(arguments))
        end

        def get_as(type : T.class, arguments = {} of Symbol => String) forall T
          __typed(Types::AsyncSearchResponse(T), get(arguments))
        end

        def status_as(arguments = {} of Symbol => String)
          __typed(Types::AsyncSearchStatus, status(arguments))
        end
      end
    end

    module Inference
      module Actions
        include TypedParsing

        def text_embedding_as(arguments = {} of Symbol => String)
          __typed(Types::TextEmbeddingResponse, text_embedding(arguments))
        end

        def sparse_embedding_as(arguments = {} of Symbol => String)
          __typed(Types::SparseEmbeddingResponse, sparse_embedding(arguments))
        end

        def rerank_as(arguments = {} of Symbol => String)
          __typed(Types::RerankResponse, rerank(arguments))
        end

        def completion_as(arguments = {} of Symbol => String)
          __typed(Types::CompletionResponse, completion(arguments))
        end
      end
    end

    module Esql
      module Actions
        include TypedParsing

        # Typed variant of `query`, for the default JSON format.
        def query_as(arguments = {} of Symbol => String)
          __typed(Types::EsqlResponse, query(arguments))
        end
      end
    end
  end
end
