module Elasticsearch
  module ESQL
    # ES|QL functions as expression strings, for `where`, `eval`, `stats` and `by:`.
    # Fields are escaped with `ESQL.identifier` and values with `ESQL.literal`.
    #
    # ```
    # F = Elasticsearch::ESQL::Functions
    #
    # Elasticsearch::ESQL.from("books")
    #   .where(F.match("title", user_input, {fuzziness: "AUTO"}))
    #   .stats(total: F.count, price: F.avg("price"))
    # ```
    #
    # *options* are named function options, such as `{fuzziness: "AUTO"}`.
    #
    # The minimum versions below are for the stack; "preview" means a technical preview.
    module Functions
      # A value searched for.
      alias Value = String | Int::Primitive | Float::Primitive | Bool

      # `MATCH(field, query)`. 8.17+ (preview) and 9.0+ (GA in 9.1); options need 8.18+ or 9.0+.
      def self.match(field : Name, query : Value, options : Hash | NamedTuple | Nil = nil) : String
        call("MATCH", [ESQL.identifier(field), ESQL.literal(query)], options)
      end

      # `MATCH_PHRASE(field, query)`. 8.19+ or 9.1+.
      def self.match_phrase(field : Name, query : String, options : Hash | NamedTuple | Nil = nil) : String
        call("MATCH_PHRASE", [ESQL.identifier(field), ESQL.literal(query)], options)
      end

      # `MULTI_MATCH(query, field, ...)`. **Only 9.1 to 9.3** (preview): Elasticsearch
      # removed it in 9.4. Elsewhere, join several `.match` calls with `OR`.
      def self.multi_match(query : Value, *fields : Name, options : Hash | NamedTuple | Nil = nil) : String
        arguments = [ESQL.literal(query)]
        fields.each { |field| arguments << ESQL.identifier(field) }
        call("MULTI_MATCH", arguments, options)
      end

      # `QSTR(query)`, a query string query. *query* is query string syntax, so escape
      # user input for it or use `.match`. 8.17+ or 9.0+ (preview, GA in 9.1); options
      # need 8.19+ or 9.0+.
      def self.qstr(query : String, options : Hash | NamedTuple | Nil = nil) : String
        call("QSTR", [ESQL.literal(query)], options)
      end

      # `KQL(query)`. *query* is KQL syntax. 8.18+ or 9.0+ (preview, GA in 9.1); options
      # need 9.3+.
      def self.kql(query : String, options : Hash | NamedTuple | Nil = nil) : String
        call("KQL", [ESQL.literal(query)], options)
      end

      # `KNN(field, vector)`. 9.2+ (preview, GA in 9.4).
      def self.knn(field : Name, query : Array(T), options : Hash | NamedTuple | Nil = nil) : String forall T
        call("KNN", [ESQL.identifier(field), ESQL.literal(query)], options)
      end

      # `SCORE(expression)`, the score of full-text functions. *expression* is inserted
      # as it is, so build it with the methods above. 9.3+ (preview).
      def self.score(expression : String) : String
        "SCORE(#{expression})"
      end

      # `COUNT(*)`, or `COUNT(field)` counting its values. 8.11+.
      def self.count(field : Name? = nil) : String
        "COUNT(#{field ? ESQL.identifier(field) : "*"})"
      end

      # `COUNT_DISTINCT(field[, precision])`, an approximate count. 8.11+.
      def self.count_distinct(field : Name, precision : Int? = nil) : String
        arguments = [ESQL.identifier(field)]
        arguments << ESQL.literal(precision) if precision
        call("COUNT_DISTINCT", arguments)
      end

      # `SUM(field)`. 8.11+.
      def self.sum(field : Name) : String
        call("SUM", [ESQL.identifier(field)])
      end

      # `AVG(field)`. 8.11+.
      def self.avg(field : Name) : String
        call("AVG", [ESQL.identifier(field)])
      end

      # `MIN(field)`. 8.11+.
      def self.min(field : Name) : String
        call("MIN", [ESQL.identifier(field)])
      end

      # `MAX(field)`. 8.11+.
      def self.max(field : Name) : String
        call("MAX", [ESQL.identifier(field)])
      end

      # `MEDIAN(field)`, an approximation. 8.11+.
      def self.median(field : Name) : String
        call("MEDIAN", [ESQL.identifier(field)])
      end

      # `PERCENTILE(field, percentile)`, an approximation. 8.11+.
      def self.percentile(field : Name, percentile : Int | Float) : String
        call("PERCENTILE", [ESQL.identifier(field), ESQL.literal(percentile)])
      end

      # `VALUES(field)`, all values as a multivalue. 8.14+ (preview, GA in 9.4).
      def self.values(field : Name) : String
        call("VALUES", [ESQL.identifier(field)])
      end

      private def self.call(function : String, arguments : Array(String), options : Hash | NamedTuple | Nil = nil) : String
        if options && options.size > 0
          entries = [] of String
          options.each { |name, value| entries << "#{ESQL.literal(name.to_s)}: #{ESQL.literal(value)}" }
          arguments << "{#{entries.join(", ")}}"
        end
        "#{function}(#{arguments.join(", ")})"
      end
    end
  end
end
