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

      # `metrics` is one or an Array of field names or `{field: ..., missing: ...}` entries:
      # `A.top_metrics("price", sort: {year: "desc"})`
      def top_metrics(metrics, *, sort, **options) : Aggregation
        metrics = metrics.is_a?(Array) ? metrics.map { |metric| lookup(metric) } : lookup(metrics)
        build_without_field("top_metrics", options, metrics: metrics, sort: sort)
      end

      # `value` and `weight` are field names or `{field: ..., missing: ...}` entries.
      def weighted_avg(*, value, weight, **options) : Aggregation
        build_without_field("weighted_avg", options, value: lookup(value), weight: lookup(weight))
      end

      def percentile_ranks(field, values : Array, **options) : Aggregation
        build("percentile_ranks", field, options.merge(values: values))
      end

      def median_absolute_deviation(field, **options) : Aggregation
        build("median_absolute_deviation", field, options)
      end

      def boxplot(field, **options) : Aggregation
        build("boxplot", field, options)
      end

      def string_stats(field, **options) : Aggregation
        build("string_stats", field, options)
      end

      # Goes inside a `date_histogram` or `composite`. Without a field it is the rate of documents:
      # `A.rate(unit: "month")`
      def rate(field = nil, **options) : Aggregation
        build_without_field("rate", options.merge(field: field.try(&.to_s)))
      end

      # The distinct values of an `integer` or `long` field (Elasticsearch 9.6+).
      def roaring_bitmap(field, **options) : Aggregation
        build("roaring_bitmap", field, options)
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

      # Each term is a field name or a `{field: ..., missing: ...}` entry:
      # `A.multi_terms(["genre", {field: "language", missing: "en"}])`
      def multi_terms(terms : Array, **options) : Aggregation
        build_without_field("multi_terms", options, terms: terms.map { |term| lookup(term) })
      end

      def auto_date_histogram(field, **options) : Aggregation
        build("auto_date_histogram", field, options)
      end

      def rare_terms(field, **options) : Aggregation
        build("rare_terms", field, options)
      end

      def significant_text(field, **options) : Aggregation
        build("significant_text", field, options)
      end

      def categorize_text(field, **options) : Aggregation
        build("categorize_text", field, options)
      end

      def sampler(**options) : Aggregation
        build_without_field("sampler", options)
      end

      def random_sampler(probability, **options) : Aggregation
        build_without_field("random_sampler", options, probability: probability)
      end

      def geohash_grid(field, **options) : Aggregation
        build("geohash_grid", field, options)
      end

      def geotile_grid(field, **options) : Aggregation
        build("geotile_grid", field, options)
      end

      # The body of a `filter` aggregation is the query itself, so it has no options.
      def filter(query : Query) : Aggregation
        Aggregation.new("filter", query.to_h)
      end

      # `A.filters({errors: Q.term("level", "error")}, other_bucket_key: "rest")`
      def filters(queries : Hash | NamedTuple, **options) : Aggregation
        build_without_field("filters", options, filters: named_queries(queries))
      end

      # `A.adjacency_matrix({errors: Q.term("level", "error"), api: Q.term("service", "api")})`
      def adjacency_matrix(filters : Hash | NamedTuple, **options) : Aggregation
        build_without_field("adjacency_matrix", options, filters: named_queries(filters))
      end

      def diversified_sampler(field, **options) : Aggregation
        build("diversified_sampler", field, options)
      end

      # From parent documents to their children of the `join` relation `type`.
      def children(type, **options) : Aggregation
        build_without_field("children", options, type: type.to_s)
      end

      # From child documents of the `join` relation `type` to their parents.
      def parent(type, **options) : Aggregation
        build_without_field("parent", options, type: type.to_s)
      end

      def geo_bounds(field, **options) : Aggregation
        build("geo_bounds", field, options)
      end

      # Over `geo_shape` fields it needs a Gold, Platinum or Enterprise license.
      def geo_centroid(field, **options) : Aggregation
        build("geo_centroid", field, options)
      end

      # `A.geo_distance("location", origin: "52.37,4.89", ranges: [{to: 1000}, {from: 1000}])`
      def geo_distance(field, *, origin, ranges : Array, **options) : Aggregation
        build("geo_distance", field, options.merge(origin: origin, ranges: ranges))
      end

      # Needs a Gold, Platinum or Enterprise license.
      def geohex_grid(field, **options) : Aggregation
        build("geohex_grid", field, options)
      end

      # `point` and `sort` are field names or `{field: ...}` entries:
      # `A.geo_line(point: "location", sort: "at")`
      #
      # Needs a Gold, Platinum or Enterprise license.
      def geo_line(*, point, sort, **options) : Aggregation
        build_without_field("geo_line", options, point: lookup(point), sort: lookup(sort))
      end

      # `A.ip_range("ip", [{to: "10.0.0.5"}, {mask: "10.0.0.0/25"}])`
      def ip_range(field, ranges : Array, **options) : Aggregation
        build("ip_range", field, options.merge(ranges: ranges))
      end

      def ip_prefix(field, *, prefix_length, **options) : Aggregation
        build("ip_prefix", field, options.merge(prefix_length: prefix_length))
      end

      def variable_width_histogram(field, *, buckets, **options) : Aggregation
        build("variable_width_histogram", field, options.merge(buckets: buckets))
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

      def stats_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("stats_bucket", options, buckets_path: buckets_path)
      end

      def percentiles_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("percentiles_bucket", options, buckets_path: buckets_path)
      end

      def extended_stats_bucket(buckets_path : String | Array, **options) : Aggregation
        build_without_field("extended_stats_bucket", options, buckets_path: buckets_path)
      end

      # Goes inside a histogram, on the path of a `cardinality` aggregation.
      def cumulative_cardinality(buckets_path : String | Array, **options) : Aggregation
        build_without_field("cumulative_cardinality", options, buckets_path: buckets_path)
      end

      def serial_diff(buckets_path : String | Array, **options) : Aggregation
        build_without_field("serial_diff", options, buckets_path: buckets_path)
      end

      # `A.normalize("sales", method: "percent_of_sum")`
      def normalize(buckets_path : String | Array, *, method, **options) : Aggregation
        build_without_field("normalize", options, buckets_path: buckets_path, method: method)
      end

      # Goes inside a histogram, on the path of a `percentiles` aggregation.
      def moving_percentiles(buckets_path : String | Array, *, window, **options) : Aggregation
        build_without_field("moving_percentiles", options, buckets_path: buckets_path, window: window)
      end

      # `A.moving_fn("sales", "MovingFunctions.max(values)", window: 3)`
      def moving_fn(buckets_path : String | Array, script, *, window, **options) : Aggregation
        build_without_field("moving_fn", options, buckets_path: buckets_path, script: script, window: window)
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

      # Any aggregation type: `A.raw("matrix_stats", {fields: ["price", "year"]})`
      def raw(type, params : Hash | NamedTuple, **options) : Aggregation
        Aggregation.new(type.to_s, DSL.json(params).as_h.merge(DSL.object(options)))
      end

      private def build(type : String, field, options : NamedTuple) : Aggregation
        build_without_field(type, options, field: field.to_s)
      end

      private def build_without_field(kind : String, options : NamedTuple, **required) : Aggregation
        params = DSL.object(options)
        required.each { |key, value| params[key.to_s] = DSL.json(value) }
        Aggregation.new(kind, params)
      end

      private def lookup(field : String | Symbol)
        {field: field.to_s}
      end

      private def lookup(entry)
        entry
      end

      private def named_queries(queries : Hash | NamedTuple) : Hash(String, JSON::Any)
        named = {} of String => JSON::Any
        queries.each { |name, query| named[name.to_s] = query_json(query) }
        named
      end

      private def query_json(query : Query) : JSON::Any
        DSL.json(query)
      end
    end
  end
end
