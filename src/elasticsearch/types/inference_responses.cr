require "json"

module Elasticsearch
  module Types
    # A float embedding, or a byte or bit embedding when `T` is `Int8`.
    struct DenseEmbedding(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property embedding : Array(T)
    end

    # Only one of the three is returned, depending on the endpoint's `element_type`.
    struct TextEmbeddingResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property text_embedding : Array(DenseEmbedding(Float64))?
      property text_embedding_bytes : Array(DenseEmbedding(Int8))?
      # Each byte packs eight dimensions.
      property text_embedding_bits : Array(DenseEmbedding(Int8))?
    end

    struct SparseEmbedding
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property is_truncated : Bool
      # Token to weight.
      property embedding : Hash(String, Float64)
    end

    struct SparseEmbeddingResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property sparse_embedding : Array(SparseEmbedding)
    end

    struct RankedDocument
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      # Position of the document in the request's `input`.
      property index : Int32
      property relevance_score : Float64
      property text : String?
    end

    struct RerankResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property rerank : Array(RankedDocument)
    end

    struct CompletionResult
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property result : String
    end

    struct CompletionResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property completion : Array(CompletionResult)
    end
  end
end
