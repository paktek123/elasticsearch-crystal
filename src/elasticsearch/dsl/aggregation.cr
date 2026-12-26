require "json"

require "./query"

module Elasticsearch
  module DSL
    # One aggregation, possibly with sub-aggregations. Build one with `DSL::A`.
    class Aggregation
      include Renderable

      def initialize(@type : String, @params : Hash(String, JSON::Any),
                     @aggregations = {} of String => Aggregation)
      end

      # Returns a copy with a sub-aggregation added (or replaced) under `name`.
      def aggs(name, aggregation : Aggregation) : Aggregation
        Aggregation.new(@type, @params, @aggregations.merge({name.to_s => aggregation}))
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          json.field(@type) { @params.to_json(json) }
          json.field("aggs") { @aggregations.to_json(json) } unless @aggregations.empty?
        end
      end
    end

    # Aggregation helpers. Extra named arguments are passed on as options;
    # `raw` covers the aggregation types without a helper.
    #
    # ```
    # A = Elasticsearch::DSL::A
    # A.terms("genre", size: 5).aggs("avg_price", A.avg("price"))
    # ```
    module A
      extend self

      def terms(field, **options) : Aggregation
        build("terms", field, options)
      end

      # Needs `calendar_interval:` or `fixed_interval:`.
      def date_histogram(field, **options) : Aggregation
        build("date_histogram", field, options)
      end

      def avg(field, **options) : Aggregation
        build("avg", field, options)
      end

      def sum(field, **options) : Aggregation
        build("sum", field, options)
      end

      def min(field, **options) : Aggregation
        build("min", field, options)
      end

      def max(field, **options) : Aggregation
        build("max", field, options)
      end

      def cardinality(field, **options) : Aggregation
        build("cardinality", field, options)
      end

      def value_count(field, **options) : Aggregation
        build("value_count", field, options)
      end

      def stats(field, **options) : Aggregation
        build("stats", field, options)
      end

      def extended_stats(field, **options) : Aggregation
        build("extended_stats", field, options)
      end

      def percentiles(field, **options) : Aggregation
        build("percentiles", field, options)
      end

      def top_hits(**options) : Aggregation
        build_without_field("top_hits", options)
      end

      # Needs `interval:`.
      def histogram(field, **options) : Aggregation
        build("histogram", field, options)
      end

      # `A.range("price", [{to: 10}, {from: 10}])`
      def range(field, ranges : Array, **options) : Aggregation
        build("range", field, options.merge(ranges: ranges))
      end

      def date_range(field, ranges : Array, **options) : Aggregation
        build("date_range", field, options.merge(ranges: ranges))
      end

      def missing(field, **options) : Aggregation
        build("missing", field, options)
      end

      def significant_terms(field, **options) : Aggregation
        build("significant_terms", field, options)
      end

      # The body of a `filter` aggregation is the query itself, so it has no options.
      def filter(query : Query) : Aggregation
        Aggregation.new("filter", query.to_h)
      end

      # `A.filters({errors: Q.term("level", "error")}, other_bucket_key: "rest")`
      def filters(queries : Hash | NamedTuple, **options) : Aggregation
        named = {} of String => JSON::Any
        queries.each { |name, query| named[name.to_s] = query_json(query) }
        build_without_field("filters", options, filters: named)
      end

      def nested(path, **options) : Aggregation
        build_without_field("nested", options, path: path.to_s)
      end

      def reverse_nested(**options) : Aggregation
        build_without_field("reverse_nested", options)
      end

      def global(**options) : Aggregation
        build_without_field("global", options)
      end

      # Each source is a one-entry Hash or NamedTuple from its name to an aggregation:
      # `A.composite([{genre: A.terms("genre")}], size: 100)`
      def composite(sources : Array, **options) : Aggregation
        build_without_field("composite", options, sources: sources)
      end

      def avg_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("avg_bucket", options, buckets_path: buckets_path)
      end

      def sum_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("sum_bucket", options, buckets_path: buckets_path)
      end

      def min_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("min_bucket", options, buckets_path: buckets_path)
      end

      def max_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("max_bucket", options, buckets_path: buckets_path)
      end

      def derivative(buckets_path : String | Array, **options) : Aggregation
        build_without_field("derivative", options, buckets_path: buckets_path)
      end

      def cumulative_sum(buckets_path : String | Array, **options) : Aggregation
        build_without_field("cumulative_sum", options, buckets_path: buckets_path)
      end

      # `buckets_path` maps the variables of the script to paths:
      # `A.bucket_script({total: "sales"}, "params.total * 2")`
      def bucket_script(buckets_path : String | Array | Hash | NamedTuple, script, **options) : Aggregation
        build_without_field("bucket_script", options, buckets_path: buckets_path, script: script)
      end

      def bucket_selector(buckets_path : String | Array | Hash | NamedTuple, script, **options) : Aggregation
        build_without_field("bucket_selector", options, buckets_path: buckets_path, script: script)
      end

      def bucket_sort(**options) : Aggregation
        build_without_field("bucket_sort", options)
      end

      # Any aggregation type: `A.raw("median_absolute_deviation", {field: "price"})`
      def raw(type, params : Hash | NamedTuple, **options) : Aggregation
        Aggregation.new(type.to_s, DSL.json(params).as_h.merge(DSL.object(options)))
      end

      private def build(type : String, field, options : NamedTuple) : Aggregation
        build_without_field(type, options, field: field.to_s)
      end

      private def build_without_field(type : String, options : NamedTuple, **required) : Aggregation
        params = DSL.object(options)
        required.each { |key, value| params[key.to_s] = DSL.json(value) }
        Aggregation.new(type, params)
      end

      private def query_json(query : Query) : JSON::Any
        DSL.json(query)
      end
    end
  end
end
