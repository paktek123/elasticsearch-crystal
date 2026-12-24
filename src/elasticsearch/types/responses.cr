require "json"

module Elasticsearch
  # Opt-in typed responses. Every struct tolerates unknown fields
  # (`JSON::Serializable::Unmapped`) so newer ES versions do not break parsing.
  module Types
    struct ShardStatistics
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property total : Int32
      property successful : Int32
      property skipped : Int32?
      property failed : Int32
      property failures : Array(JSON::Any)?
    end

    struct TotalHits
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property value : Int64
      property relation : String
    end

    struct Hit(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      @[JSON::Field(key: "_index")]
      property index : String
      @[JSON::Field(key: "_id")]
      property id : String?
      @[JSON::Field(key: "_score")]
      property score : Float64?
      @[JSON::Field(key: "_source")]
      property source : T?
      property sort : Array(JSON::Any)?
      property highlight : Hash(String, Array(String))?
    end

    struct HitsMetadata(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property total : TotalHits?
      property max_score : Float64?
      property hits : Array(Hit(T))
    end

    struct SearchResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64
      property timed_out : Bool
      @[JSON::Field(key: "_shards")]
      property shards : ShardStatistics
      property hits : HitsMetadata(T)
      property aggregations : JSON::Any?
      property pit_id : String?
      @[JSON::Field(key: "_scroll_id")]
      property scroll_id : String?
    end

    struct GetResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      @[JSON::Field(key: "_index")]
      property index : String
      @[JSON::Field(key: "_id")]
      property id : String
      @[JSON::Field(key: "_version")]
      property version : Int64?
      @[JSON::Field(key: "_seq_no")]
      property seq_no : Int64?
      @[JSON::Field(key: "_primary_term")]
      property primary_term : Int64?
      # `false` for a missing document, and for an `mget` item that failed.
      property found : Bool = false
      @[JSON::Field(key: "_source")]
      property source : T?
      # Set only on `mget` items that failed (e.g. the index does not exist).
      property error : BulkItemError?
    end

    struct IndexResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      @[JSON::Field(key: "_index")]
      property index : String
      @[JSON::Field(key: "_id")]
      property id : String
      @[JSON::Field(key: "_version")]
      property version : Int64
      property result : String
      @[JSON::Field(key: "_shards")]
      property shards : ShardStatistics?
      @[JSON::Field(key: "_seq_no")]
      property seq_no : Int64?
      @[JSON::Field(key: "_primary_term")]
      property primary_term : Int64?
    end

    # A delete returns the same write-result fields as an index request.
    alias DeleteResponse = IndexResponse

    # The `get` section of an update response, present when `_source` is requested.
    struct InlineGet(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property found : Bool
      @[JSON::Field(key: "_seq_no")]
      property seq_no : Int64?
      @[JSON::Field(key: "_primary_term")]
      property primary_term : Int64?
      @[JSON::Field(key: "_source")]
      property source : T?
    end

    struct UpdateResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      @[JSON::Field(key: "_index")]
      property index : String
      @[JSON::Field(key: "_id")]
      property id : String
      @[JSON::Field(key: "_version")]
      property version : Int64
      property result : String
      @[JSON::Field(key: "_shards")]
      property shards : ShardStatistics?
      @[JSON::Field(key: "_seq_no")]
      property seq_no : Int64?
      @[JSON::Field(key: "_primary_term")]
      property primary_term : Int64?
      property get : InlineGet(T)?
    end

    struct MgetResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property docs : Array(GetResponse(T))
    end

    # Response of `delete_by_query` and `update_by_query`. Every field is optional:
    # with `wait_for_completion=false` only `task` is returned.
    struct ByQueryResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64?
      property timed_out : Bool?
      property total : Int64?
      property deleted : Int64?
      property updated : Int64?
      property batches : Int64?
      property version_conflicts : Int64?
      property noops : Int64?
      property failures : Array(JSON::Any)?
      property task : String?
    end

    struct CountResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property count : Int64
      @[JSON::Field(key: "_shards")]
      property shards : ShardStatistics
    end

    struct BulkItemError
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property type : String
      property reason : String?
    end

    struct BulkItem
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      @[JSON::Field(key: "_index")]
      property index : String
      @[JSON::Field(key: "_id")]
      property id : String?
      @[JSON::Field(key: "_version")]
      property version : Int64?
      property result : String?
      property status : Int32
      property error : BulkItemError?
    end

    struct BulkResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64
      property errors : Bool
      # Each item is a single-key object: {"index" | "create" | "update" | "delete" => BulkItem}
      property items : Array(Hash(String, BulkItem))
    end
  end
end
