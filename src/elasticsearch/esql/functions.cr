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
    # A *field* (or date) argument takes a column name: a String or Symbol there is
    # always a name. To put a value or another function there, pass an `Expression`
    # made with `.literal` or `.expression`. `coalesce`, `concat`, `greatest` and
    # `least` mix columns and values, so they take no bare String: wrap each one in
    # `.field` or `.literal`.
    #
    # ```
    # F.coalesce(F.field("nickname"), F.literal("none"))
    # F.to_string(F.expression(F.date_trunc("1 month", "hired")))
    # ```
    #
    # The minimum versions below are for the stack; "preview" means a technical preview.
    module Functions
      # A value searched for.
      alias Value = String | Int::Primitive | Float::Primitive | Bool

      # A rendered piece of ES|QL, made by `.field`, `.literal` or `.expression`.
      record Expression, text : String

      # A column name, or an `Expression`.
      alias Operand = Name | Expression

      # An argument that may be a column or a value. Strings must be wrapped.
      alias Argument = Expression | Int::Primitive | Float::Primitive | Bool

      private TIME_UNITS = %w(millisecond milliseconds ms second seconds sec s minute minutes min m
        hour hours h day days d week weeks w month months mo quarter quarters q year years yr y)

      # The column *name*.
      def self.field(name : Name) : Expression
        Expression.new(ESQL.identifier(name))
      end

      # The value *value*, quoted and escaped.
      def self.literal(value : Value) : Expression
        Expression.new(ESQL.literal(value))
      end

      # *text* as it is, such as the result of another function. Never pass user input.
      def self.expression(text : String) : Expression
        Expression.new(text)
      end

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

      # `BUCKET(field, size)`: groups by a time span such as `"1 month"` (for dates),
      # or by a numeric width. 8.14+.
      def self.bucket(field : Operand, size : String | Int::Primitive | Float::Primitive) : String
        width = size.is_a?(String) ? time_span(size) : ESQL.literal(size)
        call("BUCKET", [operand(field), width])
      end

      # `BUCKET(field, buckets, from, to)`: at most about *buckets* groups covering the
      # range. A String *from* or *to* is a value, such as a date. 8.14+.
      def self.bucket(field : Operand, buckets : Int, from : Value | Expression, to : Value | Expression) : String
        call("BUCKET", [operand(field), ESQL.literal(buckets), bound(from), bound(to)])
      end

      # `CATEGORIZE(field)`, grouping similar text messages. Needs a platinum or trial
      # license. 8.18+ (preview, GA in 8.19) and 9.0+ (preview, GA in 9.1); options
      # need 9.2+.
      def self.categorize(field : Operand, options : Hash | NamedTuple | Nil = nil) : String
        call("CATEGORIZE", [operand(field)], options)
      end

      # `DATE_TRUNC(interval, date)`, rounding down to a time span such as `"1 month"`.
      # 8.11+.
      def self.date_trunc(interval : String, date : Operand) : String
        call("DATE_TRUNC", [time_span(interval), operand(date)])
      end

      # `DATE_DIFF(unit, start, end)`, such as with *unit* `"day"`. 8.13+.
      def self.date_diff(unit : String, start : Operand, finish : Operand) : String
        call("DATE_DIFF", [ESQL.literal(unit), operand(start), operand(finish)])
      end

      # `DATE_EXTRACT(part, date)`, such as with *part* `"year"`. 8.11+.
      def self.date_extract(part : String, date : Operand) : String
        call("DATE_EXTRACT", [ESQL.literal(part), operand(date)])
      end

      # `DATE_FORMAT([format, ]date)`. 8.11+.
      def self.date_format(date : Operand, format : String? = nil) : String
        arguments = [operand(date)]
        arguments.unshift(ESQL.literal(format)) if format
        call("DATE_FORMAT", arguments)
      end

      # `DATE_PARSE(pattern, field)`, such as with *pattern* `"yyyy-MM-dd"`. 8.11+;
      # options (`time_zone`, `locale`) need 9.3+.
      def self.date_parse(pattern : String, field : Operand, options : Hash | NamedTuple | Nil = nil) : String
        call("DATE_PARSE", [ESQL.literal(pattern), operand(field)], options)
      end

      # `NOW()`. 8.11+.
      def self.now : String
        "NOW()"
      end

      # `COALESCE(argument, ...)`, the first that is not null. 8.11+.
      def self.coalesce(first : Argument, *rest : Argument) : String
        variadic("COALESCE", first, *rest)
      end

      # `GREATEST(argument, ...)`. 8.11+.
      def self.greatest(first : Argument, *rest : Argument) : String
        variadic("GREATEST", first, *rest)
      end

      # `LEAST(argument, ...)`. 8.11+.
      def self.least(first : Argument, *rest : Argument) : String
        variadic("LEAST", first, *rest)
      end

      # `TO_STRING(field)`. 8.11+.
      def self.to_string(field : Operand) : String
        call("TO_STRING", [operand(field)])
      end

      # `TO_INTEGER(field)`. 8.11+.
      def self.to_integer(field : Operand) : String
        call("TO_INTEGER", [operand(field)])
      end

      # `TO_LONG(field)`. 8.11+.
      def self.to_long(field : Operand) : String
        call("TO_LONG", [operand(field)])
      end

      # `TO_DOUBLE(field)`. 8.11+.
      def self.to_double(field : Operand) : String
        call("TO_DOUBLE", [operand(field)])
      end

      # `TO_BOOLEAN(field)`. 8.11+.
      def self.to_boolean(field : Operand) : String
        call("TO_BOOLEAN", [operand(field)])
      end

      # `TO_DATETIME(field)`. 8.11+.
      def self.to_datetime(field : Operand) : String
        call("TO_DATETIME", [operand(field)])
      end

      # `TO_IP(field)`. 8.11+; options (`leading_zeros`) need 8.19+ or 9.1+.
      def self.to_ip(field : Operand, options : Hash | NamedTuple | Nil = nil) : String
        call("TO_IP", [operand(field)], options)
      end

      # `STD_DEV(field)`, the population standard deviation. 8.18+ or 9.0+.
      def self.std_dev(field : Operand) : String
        call("STD_DEV", [operand(field)])
      end

      # `TOP(field, limit, order)`, the first *limit* values in *order*, `asc` or
      # `desc`. 8.15+.
      def self.top(field : Operand, limit : Int, order : String | Symbol = :asc) : String
        direction = order.to_s.downcase
        raise ArgumentError.new("top order must be asc or desc") unless {"asc", "desc"}.includes?(direction)
        call("TOP", [operand(field), ESQL.literal(limit), ESQL.literal(direction)])
      end

      # `WEIGHTED_AVG(field, weight)`. 8.15+.
      def self.weighted_avg(field : Operand, weight : Operand) : String
        call("WEIGHTED_AVG", [operand(field), operand(weight)])
      end

      # `CONCAT(string, string, ...)`. 8.11+.
      def self.concat(first : Argument, *rest : Argument) : String
        variadic("CONCAT", first, *rest)
      end

      # `SUBSTRING(field, start[, length])`; positions start at 1, and a negative
      # *start* counts from the end. 8.11+.
      def self.substring(field : Operand, start : Int::Primitive | Expression, length : Int::Primitive | Expression | Nil = nil) : String
        arguments = [operand(field), bound(start)]
        arguments << bound(length) if length
        call("SUBSTRING", arguments)
      end

      # `LEFT(field, length)`, the first *length* characters. 8.11+.
      def self.left(field : Operand, length : Int::Primitive | Expression) : String
        call("LEFT", [operand(field), bound(length)])
      end

      # `RIGHT(field, length)`, the last *length* characters. 8.11+.
      def self.right(field : Operand, length : Int::Primitive | Expression) : String
        call("RIGHT", [operand(field), bound(length)])
      end

      # `LENGTH(field)`, the number of characters. 8.11+.
      def self.length(field : Operand) : String
        call("LENGTH", [operand(field)])
      end

      # `TRIM(field)`, removing leading and trailing whitespace. 8.11+.
      def self.trim(field : Operand) : String
        call("TRIM", [operand(field)])
      end

      # `LTRIM(field)`, removing leading whitespace. 8.11+.
      def self.ltrim(field : Operand) : String
        call("LTRIM", [operand(field)])
      end

      # `RTRIM(field)`, removing trailing whitespace. 8.11+.
      def self.rtrim(field : Operand) : String
        call("RTRIM", [operand(field)])
      end

      # `TO_LOWER(field)`. 8.13+.
      def self.to_lower(field : Operand) : String
        call("TO_LOWER", [operand(field)])
      end

      # `TO_UPPER(field)`. 8.13+.
      def self.to_upper(field : Operand) : String
        call("TO_UPPER", [operand(field)])
      end

      # `REVERSE(field)`. 8.16+.
      def self.reverse(field : Operand) : String
        call("REVERSE", [operand(field)])
      end

      # `REPEAT(field, number)`. 8.15+.
      def self.repeat(field : Operand, number : Int::Primitive | Expression) : String
        call("REPEAT", [operand(field), bound(number)])
      end

      # `REPLACE(field, regex, replacement)`, replacing each match of the regular
      # expression *regex*. 8.11+.
      def self.replace(field : Operand, regex : String | Expression, replacement : String | Expression) : String
        call("REPLACE", [operand(field), bound(regex), bound(replacement)])
      end

      # `SPLIT(field, delimiter)`, into a multivalue. *delimiter* must be a single
      # byte. 8.11+.
      def self.split(field : Operand, delimiter : String | Expression) : String
        call("SPLIT", [operand(field), bound(delimiter)])
      end

      # `STARTS_WITH(field, prefix)`. 8.11+.
      def self.starts_with(field : Operand, prefix : String | Expression) : String
        call("STARTS_WITH", [operand(field), bound(prefix)])
      end

      # `ENDS_WITH(field, suffix)`. 8.11+.
      def self.ends_with(field : Operand, suffix : String | Expression) : String
        call("ENDS_WITH", [operand(field), bound(suffix)])
      end

      # `CONTAINS(field, substring)`. 9.2+.
      def self.contains(field : Operand, substring : String | Expression) : String
        call("CONTAINS", [operand(field), bound(substring)])
      end

      # `LOCATE(field, substring[, start])`, the position of *substring*, counting
      # from 1, or 0 if it is not there. 8.14+.
      def self.locate(field : Operand, substring : String | Expression, start : Int::Primitive | Expression | Nil = nil) : String
        arguments = [operand(field), bound(substring)]
        arguments << bound(start) if start
        call("LOCATE", arguments)
      end

      private def self.operand(argument : Operand) : String
        argument.is_a?(Expression) ? argument.text : ESQL.identifier(argument)
      end

      private def self.bound(value : Value | Expression) : String
        value.is_a?(Expression) ? value.text : ESQL.literal(value)
      end

      # ES|QL does not quote time spans, so only `<integer> <unit>` gets through.
      private def self.time_span(span : String) : String
        unit = span.match(/\A[1-9][0-9]* +([a-zA-Z]+)\z/).try(&.[1])
        unless unit && TIME_UNITS.includes?(unit.downcase)
          raise ArgumentError.new("Invalid time span #{span.inspect}: expected one like \"1 month\"")
        end
        span
      end

      private def self.variadic(function : String, *arguments : Argument) : String
        rendered = [] of String
        arguments.each { |argument| rendered << bound(argument) }
        call(function, rendered)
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
