require "json"

module Elasticsearch
  # Builds Query DSL search bodies in code: `DSL::Search`, queries (`DSL::Q`),
  # aggregations (`DSL::A`) and retrievers (`DSL::R`), and index mappings
  # (`DSL::Mapping`). Every object is immutable.
  #
  # ```
  # alias Q = Elasticsearch::DSL::Q
  #
  # search = Elasticsearch::DSL::Search.new
  #   .query(Q.match("title", "crystal") & ~Q.term("status", "draft"))
  #   .filter(Q.range("year", gte: 2020))
  #   .size(5)
  # client.search({:index => "books", :body => search})
  # ```
  module DSL
    # Renders through `to_json(JSON::Builder)`; `to_h` returns a fresh copy.
    module Renderable
      def to_h : Hash(String, JSON::Any)
        JSON.parse(to_json).as_h
      end
    end

    # :nodoc:
    def self.json(value) : JSON::Any
      JSON.parse(value.to_json)
    end

    # :nodoc:
    # Options as a JSON object, leaving out the nil ones.
    def self.object(options : NamedTuple) : Hash(String, JSON::Any)
      hash = {} of String => JSON::Any
      options.each do |key, value|
        hash[key.to_s] = json(value) unless value.nil?
      end
      hash
    end

    # A single query clause. Build one with `DSL::Q` and combine them with `&`, `|`
    # and `~`, which behave like elasticsearch-py's `Q` objects.
    class Query
      include Renderable

      def initialize(@name : String, @params : Hash(String, JSON::Any))
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          json.field(@name) { @params.to_json(json) }
        end
      end

      # Both queries must match.
      def &(other : Query) : Query
        return other if match_all?
        return self if other.match_all?
        return self if match_none?
        return other if other.match_none?

        left, right = self, other
        left_bool = left.as?(BoolQuery).try { |q| q if q.mergeable? }
        right_bool = right.as?(BoolQuery).try { |q| q if q.mergeable? }
        if left_bool && right_bool
          left_bool.merge(right_bool)
        elsif left_bool
          left_bool.with_must(right, first: false)
        elsif right_bool
          right_bool.with_must(left, first: true)
        else
          BoolQuery.new(must: [left, right] of Query)
        end
      end

      # At least one of the queries must match.
      def |(other : Query) : Query
        return self if match_all? || other.match_none?
        return other if other.match_all? || match_none?
        BoolQuery.new(should: alternatives + other.alternatives)
      end

      # The query must not match.
      def ~ : Query
        return Q.match_none if match_all?
        return Q.match_all if match_none?
        BoolQuery.new(must_not: [self] of Query)
      end

      # :nodoc:
      def match_all? : Bool
        @name == "match_all" && @params.empty?
      end

      # :nodoc:
      def match_none? : Bool
        @name == "match_none" && @params.empty?
      end

      # :nodoc:
      # The clauses this query contributes to the `should` list of an `|`.
      def alternatives : Array(Query)
        [self] of Query
      end
    end

    # A `bool` query. `params` holds options such as `boost`; a query with any of
    # them is never merged into another one, so that they keep applying to it alone.
    class BoolQuery < Query
      # :nodoc:
      getter must : Array(Query), should : Array(Query), filter : Array(Query), must_not : Array(Query)

      def initialize(@must = [] of Query, @should = [] of Query, @filter = [] of Query,
                     @must_not = [] of Query, @minimum_should_match : JSON::Any? = nil,
                     params = {} of String => JSON::Any)
        super("bool", params)
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          json.field("bool") do
            json.object do
              {"must" => @must, "should" => @should, "filter" => @filter, "must_not" => @must_not}.each do |key, clauses|
                json.field(key) { clauses.to_json(json) } unless clauses.empty?
              end
              if minimum = @minimum_should_match
                json.field("minimum_should_match") { minimum.to_json(json) }
              end
              @params.each { |key, value| json.field(key) { value.to_json(json) } }
            end
          end
        end
      end

      def ~ : Query
        return Q.match_none if match_all?
        # "Fewer than N of the should clauses" can only be said by negating the whole query.
        return super unless mergeable? && required_should <= 1

        negations = (@must + @filter).map { |q| (~q).as(Query) } + @must_not
        negations << BoolQuery.new(must_not: @should) if required_should == 1
        negations.size == 1 ? negations.first : BoolQuery.new(should: negations)
      end

      # :nodoc:
      def match_all? : Bool
        @params.empty? && {@must, @should, @filter, @must_not}.all?(&.empty?) &&
          (@minimum_should_match.try(&.as_i64?) || 0) == 0
      end

      # :nodoc:
      def match_none? : Bool
        false
      end

      # :nodoc:
      def alternatives : Array(Query)
        should_only = @params.empty? && @minimum_should_match.nil? && !@should.empty? &&
                      {@must, @filter, @must_not}.all?(&.empty?)
        should_only ? @should : [self] of Query
      end

      # :nodoc:
      # False when merging could change the meaning: extra options, or a
      # `minimum_should_match` that is a percentage, negative or unreachable.
      def mergeable? : Bool
        return false unless @params.empty?
        return true unless minimum = @minimum_should_match
        count = minimum.as_i64?
        !count.nil? && 0 <= count <= @should.size
      end

      # :nodoc:
      # How many `should` clauses a document has to match (for mergeable queries).
      def required_should : Int64
        return 0_i64 if @should.empty?
        count = @minimum_should_match.try(&.as_i64?) || 0_i64
        @must.empty? && @filter.empty? && count < 1 ? 1_i64 : count
      end

      # :nodoc:
      def with_must(clause : Query, first : Bool) : BoolQuery
        # Adding a `must` would make required `should` clauses optional, so say how many are needed.
        minimum = @minimum_should_match
        minimum = JSON::Any.new(required_should) if !@should.empty? && @must.empty? && @filter.empty?
        must = first ? [clause] of Query + @must : @must + [clause]
        BoolQuery.new(must, @should, @filter, @must_not, minimum)
      end

      # :nodoc:
      def merge(other : BoolQuery) : BoolQuery
        must = @must + other.must
        optional = [] of {Array(Query), Int64}
        {self, other}.each do |query|
          next if query.should.empty?
          count = query.required_should
          if count == query.should.size
            must += query.should
          else
            optional << {query.should, count}
          end
        end

        should = [] of Query
        minimum = nil
        if optional.size == 2 && optional.all? { |(_, count)| count == 0 }
          should = optional[0][0] + optional[1][0]
          minimum = JSON::Any.new(0_i64)
        elsif !optional.empty?
          # Only one list can stay at this level. A purely scoring list (count 0)
          # must be that one, as nesting it would make it required.
          optional.reverse! if optional.size == 2 && optional[1][1] == 0
          should, count = optional[0]
          minimum = JSON::Any.new(count)
          if nested = optional[1]?
            must += [BoolQuery.new(should: nested[0], minimum_should_match: JSON::Any.new(nested[1]))] of Query
          end
        end

        BoolQuery.new(must, should, @filter + other.filter, @must_not + other.must_not, minimum)
      end
    end

    # Query helpers. Extra named arguments are passed on as query options
    # (`boost:`, `operator:`, ...); nil ones are left out.
    module Q
      extend self

      def match_all(**options) : Query
        Query.new("match_all", DSL.object(options))
      end

      def match_none(**options) : Query
        Query.new("match_none", DSL.object(options))
      end

      def match(field, query, **options) : Query
        field_query("match", field, "query", query, options)
      end

      def match_phrase(field, query, **options) : Query
        field_query("match_phrase", field, "query", query, options)
      end

      def multi_match(query, fields : Array, **options) : Query
        Query.new("multi_match", DSL.object(options).merge({"query" => DSL.json(query), "fields" => DSL.json(fields)}))
      end

      def term(field, value, **options) : Query
        field_query("term", field, "value", value, options)
      end

      def terms(field, values : Enumerable, **options) : Query
        Query.new("terms", DSL.object(options).merge({field.to_s => DSL.json(values.to_a)}))
      end

      # `Q.range("age", gte: 18, lt: 65)`
      def range(field, **options) : Query
        Query.new("range", {field.to_s => JSON::Any.new(DSL.object(options))})
      end

      def exists(field) : Query
        Query.new("exists", {"field" => DSL.json(field.to_s)})
      end

      def prefix(field, value, **options) : Query
        field_query("prefix", field, "value", value, options)
      end

      def wildcard(field, value, **options) : Query
        field_query("wildcard", field, "value", value, options)
      end

      def ids(values : Enumerable, **options) : Query
        Query.new("ids", DSL.object(options).merge({"values" => DSL.json(values.to_a)}))
      end

      def constant_score(filter : Query, **options) : Query
        compound("constant_score", {filter: filter}, options)
      end

      # Scores by the best matching of `queries`, one query or an Array of them.
      def dis_max(queries, **options) : Query
        compound("dis_max", {queries: clauses(queries)}, options)
      end

      def boosting(*, positive : Query, negative : Query, negative_boost, **options) : Query
        compound("boosting", {positive: positive, negative: negative, negative_boost: negative_boost}, options)
      end

      # `Q.function_score(Q.match_all, functions: [{filter: Q.term("genre", "tech"), weight: 2}])`
      def function_score(query : Query, *, functions : Array, **options) : Query
        compound("function_score", {query: query, functions: functions}, options)
      end

      # `Q.script_score(Q.match_all, script: {source: "doc['likes'].value"})`
      def script_score(query : Query, *, script, **options) : Query
        compound("script_score", {query: query, script: script}, options)
      end

      def nested(path, query : Query, **options) : Query
        compound("nested", {path: path.to_s, query: query}, options)
      end

      def has_child(type, query : Query, **options) : Query
        compound("has_child", {type: type.to_s, query: query}, options)
      end

      def has_parent(parent_type, query : Query, **options) : Query
        compound("has_parent", {parent_type: parent_type.to_s, query: query}, options)
      end

      def match_phrase_prefix(field, query, **options) : Query
        field_query("match_phrase_prefix", field, "query", query, options)
      end

      def match_bool_prefix(field, query, **options) : Query
        field_query("match_bool_prefix", field, "query", query, options)
      end

      # `query` is parsed as Lucene syntax and fails on a syntax error; for text typed
      # by users, prefer `simple_query_string` or `match`.
      def query_string(query, **options) : Query
        compound("query_string", {query: query}, options)
      end

      def simple_query_string(query, **options) : Query
        compound("simple_query_string", {query: query}, options)
      end

      def fuzzy(field, value, **options) : Query
        field_query("fuzzy", field, "value", value, options)
      end

      def regexp(field, value, **options) : Query
        field_query("regexp", field, "value", value, options)
      end

      # The `knn` query clause (Elasticsearch 8.12+); `Search#knn` is the top-level search option.
      # `query_vector` is an Array, or the base64 string that `Helpers.pack_dense_vector`
      # returns (Elasticsearch 9.4+). Pass `query_vector_builder:` instead of a vector
      # to have the cluster build one.
      def knn(field, query_vector : Array | String | Nil = nil, **options) : Query
        compound("knn", {field: field.to_s, query_vector: query_vector}, options)
      end

      # For `semantic_text` fields (Elasticsearch 8.15+).
      def semantic(field, query, **options) : Query
        compound("semantic", {field: field.to_s, query: query}, options)
      end

      # Elasticsearch 8.15+.
      def sparse_vector(field, *, inference_id, query, **options) : Query
        compound("sparse_vector", {field: field.to_s, inference_id: inference_id, query: query}, options)
      end

      # `Q.geo_distance("location", {lat: 40.7, lon: -74.0}, distance: "10km")`
      def geo_distance(field, location, *, distance, **options) : Query
        Query.new("geo_distance", DSL.object(options).merge({"distance" => DSL.json(distance), field.to_s => DSL.json(location)}))
      end

      # `box` holds the corners, such as `{top_left: [-74.1, 40.73], bottom_right: [-71.12, 40.01]}`.
      def geo_bounding_box(field, box, **options) : Query
        Query.new("geo_bounding_box", DSL.object(options).merge({field.to_s => DSL.json(box)}))
      end

      # Kibana Query Language (Elasticsearch 9.0+, preview before 9.1).
      def kql(query, **options) : Query
        compound("kql", {query: query}, options)
      end

      # `value` is a base64-encoded roaring bitmap of the values to match (Elasticsearch 9.6+).
      def bitmap_terms(field, value : String, **options) : Query
        compound("bitmap_terms", {field: field.to_s, value: value}, options)
      end

      # Exact scoring of every document with a vector (Elasticsearch 9.6+).
      # Pass `query_vector_builder:` instead of a vector to have the cluster build one.
      def dense_vector(field, query_vector : Array | String | Nil = nil, **options) : Query
        compound("dense_vector", {field: field.to_s, query_vector: query_vector}, options)
      end

      def combined_fields(query, fields : Array, **options) : Query
        compound("combined_fields", {query: query, fields: fields}, options)
      end

      # `like` is a text, a document such as `{_index: "books", _id: "1"}`, or an Array of either.
      def more_like_this(like, *, fields : Array? = nil, **options) : Query
        compound("more_like_this", {like: like, fields: fields}, options)
      end

      # Needs `minimum_should_match:`, `minimum_should_match_field:` or `minimum_should_match_script:`.
      def terms_set(field, terms : Enumerable, **options) : Query
        body = DSL.object(options).merge({"terms" => DSL.json(terms.to_a)})
        Query.new("terms_set", {field.to_s => JSON::Any.new(body)})
      end

      # For date and `geo_point` fields: `Q.distance_feature("published_at", origin: "now", pivot: "7d")`
      def distance_feature(field, *, origin, pivot, **options) : Query
        compound("distance_feature", {field: field.to_s, origin: origin, pivot: pivot}, options)
      end

      # `Q.rank_feature("pagerank", saturation: {pivot: 8})`
      def rank_feature(field, **options) : Query
        compound("rank_feature", {field: field.to_s}, options)
      end

      # Ranks the documents given by `ids:` or `docs:` above the results of `organic`.
      def pinned(organic : Query, **options) : Query
        compound("pinned", {organic: organic}, options)
      end

      # Applies query rules to `organic` (Elasticsearch 8.15+).
      def rule(organic : Query, *, ruleset_ids, match_criteria, **options) : Query
        compound("rule", {organic: organic, ruleset_ids: ruleset_ids, match_criteria: match_criteria}, options)
      end

      # Matches the stored queries in `field` against `document:` or `documents:`,
      # or against an indexed document given by `index:` and `id:`.
      def percolate(field, **options) : Query
        compound("percolate", {field: field.to_s}, options)
      end

      def span_term(field, value, **options) : Query
        field_query("span_term", field, "value", value, options)
      end

      # `Q.span_near([Q.span_term("title", "quick"), Q.span_term("title", "fox")], slop: 1, in_order: true)`
      def span_near(clauses : Array, *, slop = nil, in_order = nil, **options) : Query
        compound("span_near", {clauses: clauses(clauses), slop: slop, in_order: in_order}, options)
      end

      def span_or(clauses : Array, **options) : Query
        compound("span_or", {clauses: clauses(clauses)}, options)
      end

      def span_not(*, include included : Query, exclude : Query, **options) : Query
        compound("span_not", {include: included, exclude: exclude}, options)
      end

      # `end:` is the highest position at which `match` may end.
      def span_first(match : Query, *, end last, **options) : Query
        compound("span_first", {match: match, end: last}, options)
      end

      def span_containing(*, big : Query, little : Query, **options) : Query
        compound("span_containing", {big: big, little: little}, options)
      end

      def span_within(*, big : Query, little : Query, **options) : Query
        compound("span_within", {big: big, little: little}, options)
      end

      # `match` is a `prefix`, `wildcard`, `fuzzy`, `regexp` or `range` query.
      def span_multi(match : Query, **options) : Query
        compound("span_multi", {match: match}, options)
      end

      # Lets a span query on another field take part in one on `field`.
      def span_field_masking(field, query : Query, **options) : Query
        compound("span_field_masking", {field: field.to_s, query: query}, options)
      end

      # `Q.intervals("title", {match: {query: "quick fox", max_gaps: 2}})`
      def intervals(field, rule : Hash | NamedTuple, **options) : Query
        body = DSL.object(options).merge(DSL.json(rule).as_h)
        Query.new("intervals", {field.to_s => JSON::Any.new(body)})
      end

      # Takes either a GeoJSON or WKT `shape:`, or an `indexed_shape:` such as
      # `{index: "shapes", id: "1", path: "location"}`.
      def geo_shape(field, *, shape = nil, indexed_shape = nil, relation = nil, **options) : Query
        shaped_query("geo_shape", field, shape, indexed_shape, relation, options)
      end

      # Like `geo_shape`, for `point` and `shape` fields (cartesian coordinates).
      def shape(field, *, shape = nil, indexed_shape = nil, relation = nil, **options) : Query
        shaped_query("shape", field, shape, indexed_shape, relation, options)
      end

      # `Q.script({source: "doc['likes'].value > params.min", params: {min: 1}})`
      #
      # The script is run as code, so don't build it from untrusted input; pass values in `params`.
      # Rejected when the cluster sets `search.allow_expensive_queries` to false.
      def script(script, **options) : Query
        compound("script", {script: script}, options)
      end

      # Matches a cell of a geo grid aggregation: `Q.geo_grid("location", geohash: "u0")`.
      def geo_grid(field, *, geohash = nil, geotile = nil, geohex = nil, **options) : Query
        cell = DSL.object({geohash: geohash, geotile: geotile, geohex: geohex})
        unless cell.size == 1
          raise ArgumentError.new("A 'geo_grid' query needs exactly one of geohash:, geotile: and geohex:")
        end
        Query.new("geo_grid", DSL.object(options).merge({field.to_s => JSON::Any.new(cell)}))
      end

      # Child documents of type `type` whose parent has the id `id`.
      def parent_id(type, id, **options) : Query
        compound("parent_id", {type: type.to_s, id: id.to_s}, options)
      end

      # Any other query type, with `params` (a Hash, NamedTuple or JSON object) as its body.
      # `type` and `params` are sent as given, so don't take them from untrusted input.
      #
      # `Q.raw("wrapper", {query: "eyJtYXRjaF9hbGwiOnt9fQ=="})`
      def raw(type, params, **options) : Query
        body = DSL.json(params).as_h? || raise ArgumentError.new("The params of a '#{type}' query must be an object")
        Query.new(type.to_s, DSL.object(options).merge(body))
      end

      # Each clause list takes one query or an Array of them.
      def bool(*, must = nil, should = nil, filter = nil, must_not = nil, minimum_should_match = nil, **options) : BoolQuery
        minimum = minimum_should_match.nil? ? nil : DSL.json(minimum_should_match)
        BoolQuery.new(clauses(must), clauses(should), clauses(filter), clauses(must_not), minimum, DSL.object(options))
      end

      # `{type: {...body, ...options}}`, where the body wins over an option of the same name.
      private def compound(type : String, body : NamedTuple, options : NamedTuple) : Query
        Query.new(type, DSL.object(options).merge(DSL.object(body)))
      end

      private def shaped_query(type : String, field, shape, indexed_shape, relation, options : NamedTuple) : Query
        if shape.nil? == indexed_shape.nil?
          raise ArgumentError.new("A '#{type}' query needs exactly one of shape: and indexed_shape:")
        end
        body = DSL.object({shape: shape, indexed_shape: indexed_shape, relation: relation})
        Query.new(type, DSL.object(options).merge({field.to_s => JSON::Any.new(body)}))
      end

      # `{type: {field: value}}`, or `{type: {field: {key: value, ...options}}}` with options.
      # An object value is rejected: in the short form it would be read as the options.
      private def field_query(type : String, field, key : String, value, options : NamedTuple) : Query
        extra = DSL.object(options)
        body = DSL.json(value)
        raise ArgumentError.new("The value of a '#{type}' query must not be an object") if body.as_h?
        body = JSON::Any.new({key => body}.merge(extra)) unless extra.empty?
        Query.new(type, {field.to_s => body})
      end

      private def clauses(value : Nil) : Array(Query)
        [] of Query
      end

      private def clauses(value : Query) : Array(Query)
        [value] of Query
      end

      private def clauses(value : Array) : Array(Query)
        list = [] of Query
        value.each { |query| list << query }
        list
      end
    end
  end
end
