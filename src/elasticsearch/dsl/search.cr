require "json"

require "./aggregation"

module Elasticsearch
  module DSL
    # A search request body. Every method returns a new `Search` and leaves the
    # receiver as it was. Pass one as the `:body` of `client.search`.
    class Search
      include Renderable

      @main_query : Query? = nil
      @sorting = [] of JSON::Any
      @source_filter : JSON::Any? = nil
      @size_value : Int32? = nil
      @from_value : Int32? = nil
      @aggregations = {} of String => Aggregation
      @knn_clauses = [] of JSON::Any

      protected setter main_query, sorting, source_filter, size_value, from_value, aggregations, knn_clauses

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
      # Pass `k:`, `num_candidates:`, `filter:` (a query or an Array of them), etc.
      # as named arguments, and `query_vector_builder:` instead of a vector.
      def knn(field, query_vector : Array? = nil, **options) : Search
        clause = DSL.object(options)
        clause["field"] = DSL.json(field.to_s)
        clause["query_vector"] = DSL.json(query_vector) if query_vector
        copy = dup
        copy.knn_clauses = @knn_clauses + [JSON::Any.new(clause)]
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
        end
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
