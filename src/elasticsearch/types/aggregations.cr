require "json"
require "./decoding"

module Elasticsearch
  module Types
    # Lookup of named (sub-)aggregations, shared by `SearchResponse`, `Aggregate` and `Bucket`.
    module AggregationAccess
      # The aggregation called `name`, or nil when there is none.
      def agg?(name : String) : Aggregate?
        found = aggregation_container.try(&.as_h?).try(&.[name]?)
        # An aggregation is always an object; this skips fields such as `doc_count`.
        Aggregate.new(found) if found && found.as_h?
      end

      # The aggregation called `name`. Raises `KeyError` when there is none.
      def agg(name : String) : Aggregate
        agg?(name) || raise KeyError.new("Missing aggregation: #{name.inspect}")
      end
    end

    # One aggregation result. Which readers apply depends on the aggregation type.
    struct Aggregate
      include AggregationAccess

      getter raw : JSON::Any

      def initialize(@raw : JSON::Any)
      end

      # The `value` of a single-value metric. Nil when it is JSON null, absent or
      # not a number (`scripted_metric` can return anything; read it from `raw`).
      def value : Float64?
        number = raw["value"]?.try(&.raw)
        number.to_f64 if number.is_a?(Int64 | Float64)
      end

      def value_as_string : String?
        raw["value_as_string"]?.try(&.as_s?)
      end

      # Set on single-bucket aggregations such as `filter`, `nested` and `global`.
      def doc_count : Int64?
        raw["doc_count"]?.try(&.as_i64?)
      end

      # The buckets, from either the array or the keyed object form. Raises
      # `KeyError` when the aggregation has no buckets.
      def buckets : Array(Bucket)
        buckets = raw["buckets"]?
        if list = buckets.try(&.as_a?)
          list.map { |bucket| Bucket.new(bucket) }
        elsif keyed = buckets.try(&.as_h?)
          keyed.map { |key, bucket| Bucket.new(bucket, key) }
        else
          raise KeyError.new("Aggregation has no buckets")
        end
      end

      # The hits of a `top_hits` aggregation, with each `_source` read as `T`.
      # Raises `KeyError` when the aggregation has no hits.
      def hits_as(type : T.class) : HitsMetadata(T) forall T
        Decoding.decode(HitsMetadata(T), raw["hits"].to_json)
      end

      private def aggregation_container : JSON::Any?
        raw
      end
    end

    # One bucket of a multi-bucket aggregation.
    struct Bucket
      include AggregationAccess

      getter raw : JSON::Any
      # In the keyed form this is the object key, as a string. Otherwise it is the
      # bucket's `key` (an object for `composite`), or JSON null when it has none.
      getter key : JSON::Any

      def initialize(@raw : JSON::Any, key : String? = nil)
        @key = key ? JSON::Any.new(key) : raw["key"]? || JSON::Any.new(nil)
      end

      def key_as_string : String?
        raw["key_as_string"]?.try(&.as_s?)
      end

      def doc_count : Int64
        raw["doc_count"].as_i64
      end

      private def aggregation_container : JSON::Any?
        raw
      end
    end
  end
end
