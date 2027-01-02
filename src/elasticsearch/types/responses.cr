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
      # Values requested with `fields`, `docvalue_fields`, `script_fields` or `stored_fields`.
      property fields : Hash(String, JSON::Any)?
      # Set by `collapse` with `inner_hits` and by `nested`, `has_child` and `has_parent` queries.
      property inner_hits : Hash(String, InnerHitsResult)?
      # The names of the matched queries, or name => score with `include_named_queries_score`.
      property matched_queries : Array(String) | Hash(String, Float64) | Nil
      @[JSON::Field(key: "_explanation")]
      property explanation : JSON::Any?
      # Where an inner hit of a `nested` field sits in its parent document.
      @[JSON::Field(key: "_nested")]
      property nested : NestedIdentity?
      # Fields that were not indexed, e.g. because of `ignore_above` or `ignore_malformed`.
      @[JSON::Field(key: "_ignored")]
      property ignored : Array(String)?
      property ignored_field_values : Hash(String, Array(JSON::Any))?
      @[JSON::Field(key: "_shard")]
      property shard : String?
      @[JSON::Field(key: "_node")]
      property node : String?
      @[JSON::Field(key: "_routing")]
      property routing : String?
      @[JSON::Field(key: "_seq_no")]
      property seq_no : Int64?
      @[JSON::Field(key: "_primary_term")]
      property primary_term : Int64?
      @[JSON::Field(key: "_version")]
      property version : Int64?
      @[JSON::Field(key: "_rank")]
      property rank : Int32?
    end

    # The `_nested` section of a hit. A class, as it contains itself.
    class NestedIdentity
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property field : String
      property offset : Int32
      @[JSON::Field(key: "_nested")]
      property nested : NestedIdentity?
    end

    # One named entry of `Hit#inner_hits`. Its documents are untyped, as they need not
    # have the shape of the outer documents.
    struct InnerHitsResult
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property hits : HitsMetadata(JSON::Any)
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
      # Set only on the items of an `msearch` response.
      property status : Int32?
      property suggest : JSON::Any?
      property profile : JSON::Any?
      # Set by cross-cluster searches.
      @[JSON::Field(key: "_clusters")]
      property clusters : JSON::Any?
      property num_reduce_phases : Int64?
      property terminated_early : Bool?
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

    # Response of `delete_by_query`, `update_by_query` and `reindex`. Every field is optional:
    # with `wait_for_completion=false` only `task` is returned.
    struct ByQueryResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64?
      property timed_out : Bool?
      property total : Int64?
      # Set by `reindex` only.
      property created : Int64?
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

    # A search that failed inside an `msearch` request.
    struct MsearchError
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property error : BulkItemError
      property status : Int32?
    end

    # :nodoc:
    # Picks the type of each `msearch` item by the presence of an `error` key.
    # Don't replace this with the stdlib union parser: its parse errors quote the
    # whole item, search hits included.
    struct MsearchItems(T)
      getter items : Array(SearchResponse(T) | MsearchError)

      def initialize(@items : Array(SearchResponse(T) | MsearchError))
      end

      def self.new(pull : JSON::PullParser)
        items = [] of SearchResponse(T) | MsearchError
        pull.read_array do
          raw = pull.read_raw
          items << (error?(raw) ? MsearchError.from_json(raw) : SearchResponse(T).from_json(raw))
        end
        new(items)
      end

      def to_json(json : JSON::Builder)
        @items.to_json(json)
      end

      private def self.error?(raw : String) : Bool
        pull = JSON::PullParser.new(raw)
        return false unless pull.kind.begin_object?
        pull.read_object do |key|
          return true if key == "error"
          pull.skip
        end
        false
      end
    end

    struct MsearchResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64
      @[JSON::Field(key: "responses")]
      @items : MsearchItems(T)

      # One item per search, in request order.
      def responses : Array(SearchResponse(T) | MsearchError)
        @items.items
      end

      def responses=(responses : Array(SearchResponse(T) | MsearchError))
        @items = MsearchItems(T).new(responses)
      end
    end

    # Response of `async_search.submit` and `async_search.get`.
    struct AsyncSearchResponse(T)
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      # Absent when the search completed in time and its results were not stored.
      property id : String?
      property is_partial : Bool
      property is_running : Bool
      property start_time_in_millis : Int64
      property expiration_time_in_millis : Int64
      property completion_time_in_millis : Int64?
      # Partial results while the search is running.
      property response : SearchResponse(T)
    end

    # Response of `async_search.status`.
    struct AsyncSearchStatus
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property id : String?
      property is_partial : Bool
      property is_running : Bool
      property start_time_in_millis : Int64
      property expiration_time_in_millis : Int64
      property completion_time_in_millis : Int64?
      @[JSON::Field(key: "_shards")]
      property shards : ShardStatistics
      # HTTP status of the search; set once it has completed.
      property completion_status : Int32?
    end

    struct FieldCapability
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property type : String
      property searchable : Bool
      property aggregatable : Bool
      property metadata_field : Bool?
      # The following lists are set only when the indices disagree about the field.
      property indices : Array(String)?
      property non_searchable_indices : Array(String)?
      property non_aggregatable_indices : Array(String)?
      property meta : Hash(String, JSON::Any)?
    end

    struct FieldCapsResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property indices : Array(String)
      # Field name => field type => capabilities.
      property fields : Hash(String, Hash(String, FieldCapability))
    end

    struct EsqlColumn
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property name : String
      property type : String
    end

    # The JSON response of `esql.query`.
    struct EsqlResponse
      include JSON::Serializable
      include JSON::Serializable::Unmapped

      property took : Int64?
      property is_partial : Bool?
      property columns : Array(EsqlColumn)
      # One array per row, or one per column with `"columnar": true`.
      property values : Array(Array(JSON::Any))
    end
  end
end
