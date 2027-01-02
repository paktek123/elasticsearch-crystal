require "json"

require "./aggregation"
require "./retriever"

module Elasticsearch
  module DSL
    # A search request body. Every method returns a new `Search` and leaves the
    # receiver as it was. Pass one as the `:body` of `client.search`.
    #
    # Nothing is validated here: a combination the server rejects, such as `retriever`
    # with `query`, is sent as built and answered with an `Elasticsearch::API::Error`.
    class Search
      include Renderable

      # Body fields that are kept apart from `@body`, so `extra` cannot set them.
      private RESERVED = %w(query post_filter sort _source from size aggs aggregations knn)

      @main_query : Query? = nil
      @sorting = [] of JSON::Any
      @source_filter : JSON::Any? = nil
      @size_value : Int32? = nil
      @from_value : Int32? = nil
      @aggregations = {} of String => Aggregation
      @knn_clauses = [] of JSON::Any
      @post_query : Query? = nil
      # Every other top-level field, by name. Never changed in place: copies share it.
      @body = {} of String => JSON::Any

      protected setter main_query, sorting, source_filter, size_value, from_value, aggregations, knn_clauses,
        post_query, body

      # Adds a query; all the queries added must match.
      def query(query : Query) : Search
        copy = dup
        current = @main_query
        copy.main_query = current ? current & query : query
        copy
      end

      # Like `query`, in filter context: matching documents only, no scoring.
      def filter(query : Query) : Search
        self.query(Q.bool(filter: query))
      end

      # Removes the documents matching `query`, without affecting scores.
      def exclude(query : Query) : Search
        filter(~query)
      end

      # Sets the sort order, replacing any earlier one. A String is a field name,
      # prefixed with `-` for descending; anything else is sent as given.
      #
      # `sort("-year", "title", {"price" => {"order" => "asc", "mode" => "min"}})`
      def sort(*clauses) : Search
        sorting = [] of JSON::Any
        clauses.each { |clause| sorting << sort_clause(clause) }
        copy = dup
        copy.sorting = sorting
        copy
      end

      # Which `_source` to return: false, a field pattern or an Array of them.
      def source(fields) : Search
        copy = dup
        copy.source_filter = DSL.json(fields)
        copy
      end

      # :ditto:
      def source(*, includes = nil, excludes = nil) : Search
        source(DSL.object({includes: includes, excludes: excludes}))
      end

      def size(size : Int32) : Search
        copy = dup
        copy.size_value = size
        copy
      end

      def from(from : Int32) : Search
        copy = dup
        copy.from_value = from
        copy
      end

      # Adds (or replaces) the aggregation called `name`.
      def aggs(name, aggregation : Aggregation) : Search
        copy = dup
        copy.aggregations = @aggregations.merge({name.to_s => aggregation})
        copy
      end

      # Adds an approximate kNN search (Elasticsearch 8.4+; more than one needs 8.7+).
      # `query_vector` is an Array, or the base64 string that `Helpers.pack_dense_vector`
      # returns (Elasticsearch 9.4+). Pass `k:`, `num_candidates:`, `filter:` (a query or
      # an Array of them), etc. as named arguments, and `query_vector_builder:` instead
      # of a vector.
      def knn(field, query_vector : Array | String | Nil = nil, **options) : Search
        clause = DSL.object(options)
        clause["field"] = DSL.json(field.to_s)
        clause["query_vector"] = DSL.json(query_vector) if query_vector
        copy = dup
        copy.knn_clauses = @knn_clauses + [JSON::Any.new(clause)]
        copy
      end

      # Highlights `fields`, adding to any highlighted before. The options apply to
      # those fields; without fields they apply to the whole highlighter.
      #
      # `highlight("title", "summary", fragment_size: 50).highlight(pre_tags: ["<b>"], post_tags: ["</b>"])`
      def highlight(*fields, **options) : Search
        highlight = object_at("highlight")
        if fields.empty?
          highlight = highlight.merge(DSL.object(options))
        else
          added = highlight["fields"]?.try(&.as_h.dup) || {} of String => JSON::Any
          fields.each { |field| added[field.to_s] = JSON::Any.new(DSL.object(options)) }
          highlight = highlight.merge({"fields" => JSON::Any.new(added)})
        end
        with_field("highlight", highlight)
      end

      # Filters the hits after the aggregations are computed. Calling it again ANDs.
      def post_filter(query : Query) : Search
        copy = dup
        current = @post_query
        copy.post_query = current ? current & query : query
        copy
      end

      # Keeps the top hit for each value of `field`; `inner_hits:` and such are options.
      def collapse(field, **options) : Search
        with_field("collapse", DSL.object(options).merge({"field" => DSL.json(field.to_s)}))
      end

      # Re-scores the top `window_size` hits of each shard with `query`. Other named
      # arguments (`query_weight:`, `score_mode:`, ...) go with it. Calls add up.
      def rescore(query : Query, *, window_size : Int32? = nil, **options) : Search
        rescorer = DSL.object({window_size: window_size})
        rescorer["query"] = JSON::Any.new(DSL.object(options).merge({"rescore_query" => DSL.json(query)}))
        current = @body["rescore"]?
        rescorers = current ? current.as_a? || [current] : [] of JSON::Any
        with_field("rescore", rescorers + [JSON::Any.new(rescorer)])
      end

      # Starts after the hit with these `sort` values, to read the next page.
      def search_after(values : Array | JSON::Any) : Search
        with_field("search_after", values)
      end

      # true counts all matches, false none, and an Integer counts up to that many.
      def track_total_hits(value : Bool | Int) : Search
        with_field("track_total_hits", value)
      end

      def min_score(value : Number) : Search
        with_field("min_score", value)
      end

      # The fields to return in each hit's `fields`: names, patterns or objects such as
      # `{field: "date", format: "yyyy"}`. Replaces any earlier list.
      def fields(*fields) : Search
        with_field("fields", fields.to_a.map { |field| DSL.json(field) })
      end

      # Adds (or replaces) script fields. A String is the script itself.
      #
      # `script_fields(double_price: "doc['price'].value * 2")`
      def script_fields(**fields) : Search
        added = DSL.object(fields).transform_values do |value|
          value.as_s? ? JSON::Any.new({"script" => value}) : value
        end
        with_field("script_fields", object_at("script_fields").merge(added))
      end

      # Adds (or replaces) runtime fields: `runtime_mappings(day: {type: "keyword", script: "..."})`
      def runtime_mappings(**fields) : Search
        with_field("runtime_mappings", object_at("runtime_mappings").merge(DSL.object(fields)))
      end

      # Adds (or replaces) the suggester called `name`.
      #
      # `suggest("spelling", "crystl", term: {field: "title"})`
      def suggest(name, text : String? = nil, **options) : Search
        suggester = DSL.object(options)
        suggester["text"] = JSON::Any.new(text) if text
        with_field("suggest", object_at("suggest").merge({name.to_s => JSON::Any.new(suggester)}))
      end

      # Sets the retriever tree (Elasticsearch 8.14+), replacing any earlier one. Build one
      # with `DSL::R`, or pass a Hash or NamedTuple.
      # The server rejects it together with `query` (so also `filter` and `exclude`),
      # `knn`, `search_after`, `sort` or `rescore`; `min_score` is accepted.
      def retriever(body : Retriever | Hash | NamedTuple) : Search
        with_field("retriever", body)
      end

      # Sets other top-level body fields, such as `explain: true` or `pit: {...}`,
      # replacing earlier values. Raises `ArgumentError` for `query`, `post_filter`,
      # `sort`, `_source`, `from`, `size`, `aggs`, `aggregations` and `knn`: use their methods.
      def extra(**fields) : Search
        added = DSL.object(fields)
        if name = added.keys.find { |key| RESERVED.includes?(key) }
          raise ArgumentError.new("'#{name}' has its own method and cannot be set with extra")
        end
        copy = dup
        copy.body = @body.merge(added)
        copy
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          if query = @main_query
            json.field("query") { query.to_json(json) }
          end
          json.field("sort") { @sorting.to_json(json) } unless @sorting.empty?
          unless (source = @source_filter).nil?
            json.field("_source") { source.to_json(json) }
          end
          if from = @from_value
            json.field("from", from)
          end
          if size = @size_value
            json.field("size", size)
          end
          json.field("aggs") { @aggregations.to_json(json) } unless @aggregations.empty?
          unless @knn_clauses.empty?
            json.field("knn") do
              @knn_clauses.size == 1 ? @knn_clauses.first.to_json(json) : @knn_clauses.to_json(json)
            end
          end
          if post_query = @post_query
            json.field("post_filter") { post_query.to_json(json) }
          end
          @body.each { |key, value| json.field(key) { value.to_json(json) } }
        end
      end

      private def with_field(name : String, value) : Search
        copy = dup
        copy.body = @body.merge({name => DSL.json(value)})
        copy
      end

      private def object_at(name : String) : Hash(String, JSON::Any)
        @body[name]?.try(&.as_h) || {} of String => JSON::Any
      end

      private def sort_clause(clause : String) : JSON::Any
        return DSL.json(clause) unless clause.starts_with?('-')
        DSL.json({clause.lchop('-') => {"order" => "desc"}})
      end

      private def sort_clause(clause) : JSON::Any
        DSL.json(clause)
      end
    end
  end
end
