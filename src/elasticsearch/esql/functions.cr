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
      def self.count(field : Operand? = nil) : String
        "COUNT(#{field ? operand(field) : "*"})"
      end

      # `COUNT_DISTINCT(field[, precision])`, an approximate count. 8.11+.
      def self.count_distinct(field : Operand, precision : Int? = nil) : String
        arguments = [operand(field)]
        arguments << ESQL.literal(precision) if precision
        call("COUNT_DISTINCT", arguments)
      end

      # `SUM(field)`. 8.11+.
      def self.sum(field : Operand) : String
        call("SUM", [operand(field)])
      end

      # `AVG(field)`. 8.11+.
      def self.avg(field : Operand) : String
        call("AVG", [operand(field)])
      end

      # `MIN(field)`. 8.11+.
      def self.min(field : Operand) : String
        call("MIN", [operand(field)])
      end

      # `MAX(field)`. 8.11+.
      def self.max(field : Operand) : String
        call("MAX", [operand(field)])
      end

      # `MEDIAN(field)`, an approximation. 8.11+.
      def self.median(field : Operand) : String
        call("MEDIAN", [operand(field)])
      end

      # `PERCENTILE(field, percentile)`, an approximation. 8.11+.
      def self.percentile(field : Operand, percentile : Int | Float) : String
        call("PERCENTILE", [operand(field), ESQL.literal(percentile)])
      end

      # `VALUES(field)`, all values as a multivalue. 8.14+ (preview, GA in 9.4).
      def self.values(field : Operand) : String
        call("VALUES", [operand(field)])
      end

      # The functions from here to `.percentile_over_time` aggregate each time series,
      # in the `stats` of an `ESQL.ts` query. A *window* is a time span such as
      # `"10 minutes"`; before 9.4 it must be a multiple of the `.tbucket` size.
      #
      # ```
      # Elasticsearch::ESQL.ts("metrics")
      #   .stats(total: F.sum(F.expression(F.rate("requests", "10 minutes"))), by: F.tbucket("1 hour"))
      # ```

      # `RATE(field[, window])`, the per-second rate of increase of a counter. 9.2+ (preview, GA in 9.4).
      def self.rate(field : Operand, window : String? = nil) : String
        windowed("RATE", field, window)
      end

      # `IRATE(field[, window])`, the rate of a counter from its last two points. 9.2+ (preview, GA in 9.4).
      def self.irate(field : Operand, window : String? = nil) : String
        windowed("IRATE", field, window)
      end

      # `INCREASE(field[, window])`, the increase of a counter. 9.2+ (preview, GA in 9.4).
      def self.increase(field : Operand, window : String? = nil) : String
        windowed("INCREASE", field, window)
      end

      # `DELTA(field[, window])`, the change of a gauge. 9.2+ (preview, GA in 9.4).
      def self.delta(field : Operand, window : String? = nil) : String
        windowed("DELTA", field, window)
      end

      # `IDELTA(field[, window])`, the change of a gauge between its last two points. 9.2+ (preview, GA in 9.4).
      def self.idelta(field : Operand, window : String? = nil) : String
        windowed("IDELTA", field, window)
      end

      # `DERIV(field[, window])`, the derivative of a gauge, by linear regression. 9.3+ (preview, GA in 9.4).
      def self.deriv(field : Operand, window : String? = nil) : String
        windowed("DERIV", field, window)
      end

      # `AVG_OVER_TIME(field[, window])`, the average. 9.2+ (preview, GA in 9.4).
      def self.avg_over_time(field : Operand, window : String? = nil) : String
        windowed("AVG_OVER_TIME", field, window)
      end

      # `MIN_OVER_TIME(field[, window])`, the minimum. 9.2+ (preview, GA in 9.4).
      def self.min_over_time(field : Operand, window : String? = nil) : String
        windowed("MIN_OVER_TIME", field, window)
      end

      # `MAX_OVER_TIME(field[, window])`, the maximum. 9.2+ (preview, GA in 9.4).
      def self.max_over_time(field : Operand, window : String? = nil) : String
        windowed("MAX_OVER_TIME", field, window)
      end

      # `SUM_OVER_TIME(field[, window])`, the sum. 9.2+ (preview, GA in 9.4).
      def self.sum_over_time(field : Operand, window : String? = nil) : String
        windowed("SUM_OVER_TIME", field, window)
      end

      # `COUNT_OVER_TIME(field[, window])`, the number of values. 9.2+ (preview, GA in 9.4).
      def self.count_over_time(field : Operand, window : String? = nil) : String
        windowed("COUNT_OVER_TIME", field, window)
      end

      # `FIRST_OVER_TIME(field[, window])`, the earliest value. 9.2+ (preview, GA in 9.4).
      def self.first_over_time(field : Operand, window : String? = nil) : String
        windowed("FIRST_OVER_TIME", field, window)
      end

      # `LAST_OVER_TIME(field[, window])`, the latest value. 9.2+ (preview, GA in 9.4).
      def self.last_over_time(field : Operand, window : String? = nil) : String
        windowed("LAST_OVER_TIME", field, window)
      end

      # `STDDEV_OVER_TIME(field[, window])`, the population standard deviation. 9.3+ (preview, GA in 9.4).
      def self.stddev_over_time(field : Operand, window : String? = nil) : String
        windowed("STDDEV_OVER_TIME", field, window)
      end

      # `VARIANCE_OVER_TIME(field[, window])`, the population variance. 9.3+ (preview, GA in 9.4).
      def self.variance_over_time(field : Operand, window : String? = nil) : String
        windowed("VARIANCE_OVER_TIME", field, window)
      end

      # `PRESENT_OVER_TIME(field[, window])`, whether there is a value. 9.2+ (preview, GA in 9.4).
      def self.present_over_time(field : Operand, window : String? = nil) : String
        windowed("PRESENT_OVER_TIME", field, window)
      end

      # `ABSENT_OVER_TIME(field[, window])`, whether there is no value. 9.2+ (preview, GA in 9.4).
      def self.absent_over_time(field : Operand, window : String? = nil) : String
        windowed("ABSENT_OVER_TIME", field, window)
      end

      # `COUNT_DISTINCT_OVER_TIME(field[, precision])`, an approximate count. 9.2+
      # (preview, GA in 9.4).
      def self.count_distinct_over_time(field : Operand, precision : Int? = nil) : String
        arguments = [operand(field)]
        arguments << ESQL.literal(precision) if precision
        call("COUNT_DISTINCT_OVER_TIME", arguments)
      end

      # `PERCENTILE_OVER_TIME(field, percentile)`, an approximation. 9.3+ (preview,
      # GA in 9.4).
      def self.percentile_over_time(field : Operand, percentile : Int | Float) : String
        call("PERCENTILE_OVER_TIME", [operand(field), ESQL.literal(percentile)])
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

      # `TBUCKET(size)`: groups the rows of an `ESQL.ts` query by time spans of
      # `@timestamp`, such as `"1 hour"`. 9.2+.
      def self.tbucket(size : String) : String
        call("TBUCKET", [time_span(size)])
      end

      # `TBUCKET(buckets)`: at most about *buckets* groups, over the `@timestamp`
      # range that the query filters on. 9.4+.
      def self.tbucket(buckets : Int) : String
        call("TBUCKET", [ESQL.literal(buckets)])
      end

      # `TBUCKET(buckets, from, to)`: at most about *buckets* groups covering the
      # range. A String *from* or *to* is a value, such as a date. 9.4+.
      def self.tbucket(buckets : Int, from : Value | Expression, to : Value | Expression) : String
        call("TBUCKET", [ESQL.literal(buckets), bound(from), bound(to)])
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

      # `TRANGE(offset)`: whether `@timestamp` is within a time span, such as
      # `"1 hour"`, before now. For `where`. 9.3+.
      def self.trange(offset : String) : String
        call("TRANGE", [time_span(offset)])
      end

      # `TRANGE(start, end)`: whether `@timestamp` is in the range. A String is a
      # value, such as a date, and an Int is epoch milliseconds. 9.3+.
      def self.trange(start : Value | Expression, finish : Value | Expression) : String
        call("TRANGE", [bound(start), bound(finish)])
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
        call("TOP", [operand(field), ESQL.literal(limit), sort_order("top", order)])
      end

      # `WEIGHTED_AVG(field, weight)`. 8.15+.
      def self.weighted_avg(field : Operand, weight : Operand) : String
        call("WEIGHTED_AVG", [operand(field), operand(weight)])
      end

      # The `mv_` functions reduce, change or compare the values of multivalued fields.
      #
      # ```
      # Elasticsearch::ESQL.from("books")
      #   .eval(best: F.mv_max("ratings"), authors: F.mv_concat("author", ", "))
      # ```

      # `MV_AVG(field)`, the average of the values. 8.11+.
      def self.mv_avg(field : Operand) : String
        call("MV_AVG", [operand(field)])
      end

      # `MV_COUNT(field)`, the number of values. 8.11+.
      def self.mv_count(field : Operand) : String
        call("MV_COUNT", [operand(field)])
      end

      # `MV_DEDUPE(field)`, removing duplicate values. 8.11+.
      def self.mv_dedupe(field : Operand) : String
        call("MV_DEDUPE", [operand(field)])
      end

      # `MV_FIRST(field)`, the first value. 8.13+.
      def self.mv_first(field : Operand) : String
        call("MV_FIRST", [operand(field)])
      end

      # `MV_LAST(field)`, the last value. 8.13+.
      def self.mv_last(field : Operand) : String
        call("MV_LAST", [operand(field)])
      end

      # `MV_MAX(field)`, the largest value. 8.11+.
      def self.mv_max(field : Operand) : String
        call("MV_MAX", [operand(field)])
      end

      # `MV_MEDIAN(field)`, the median of the values. 8.11+.
      def self.mv_median(field : Operand) : String
        call("MV_MEDIAN", [operand(field)])
      end

      # `MV_MEDIAN_ABSOLUTE_DEVIATION(field)`. 8.16+.
      def self.mv_median_absolute_deviation(field : Operand) : String
        call("MV_MEDIAN_ABSOLUTE_DEVIATION", [operand(field)])
      end

      # `MV_MIN(field)`, the smallest value. 8.11+.
      def self.mv_min(field : Operand) : String
        call("MV_MIN", [operand(field)])
      end

      # `MV_SUM(field)`, the sum of the values. 8.11+.
      def self.mv_sum(field : Operand) : String
        call("MV_SUM", [operand(field)])
      end

      # `MV_CONCAT(field, delimiter)`, joining string values. 8.11+.
      def self.mv_concat(field : Operand, delimiter : String | Expression) : String
        call("MV_CONCAT", [operand(field), bound(delimiter)])
      end

      # `MV_PERCENTILE(field, percentile)`. 8.16+.
      def self.mv_percentile(field : Operand, percentile : Int | Float | Expression) : String
        call("MV_PERCENTILE", [operand(field), bound(percentile)])
      end

      # `MV_SLICE(field, start[, end])`, the values from *start* to *finish*; positions
      # start at 0, and a negative one counts from the end. 8.14+.
      def self.mv_slice(field : Operand, start : Int::Primitive | Expression, finish : Int::Primitive | Expression | Nil = nil) : String
        arguments = [operand(field), bound(start)]
        arguments << bound(finish) if finish
        call("MV_SLICE", arguments)
      end

      # `MV_SORT(field, order)`, sorting the values in *order*, `asc` or `desc`. 8.14+.
      def self.mv_sort(field : Operand, order : String | Symbol) : String
        call("MV_SORT", [operand(field), sort_order("mv_sort", order)])
      end

      # `MV_ZIP(left, right[, delimiter])`, joining the values of two fields pairwise,
      # with `,` unless *delimiter* is given. 8.14+.
      def self.mv_zip(left : Operand, right : Operand, delimiter : String | Expression | Nil = nil) : String
        arguments = [operand(left), operand(right)]
        arguments << bound(delimiter) if delimiter
        call("MV_ZIP", arguments)
      end

      # `MV_APPEND(first, second)`, the values of both. 8.15+.
      def self.mv_append(first : Operand, second : Operand) : String
        call("MV_APPEND", [operand(first), operand(second)])
      end

      # `MV_CONTAINS(superset, subset)`: whether *superset* has every value of *subset*.
      # 9.2+ (preview).
      def self.mv_contains(superset : Operand, subset : Operand) : String
        call("MV_CONTAINS", [operand(superset), operand(subset)])
      end

      # `MV_INTERSECTS(first, second)`: whether they share a value. 9.4+ (preview).
      def self.mv_intersects(first : Operand, second : Operand) : String
        call("MV_INTERSECTS", [operand(first), operand(second)])
      end

      # `MV_INTERSECTION(first, second)`, the values in both. 9.3+ (preview).
      def self.mv_intersection(first : Operand, second : Operand) : String
        call("MV_INTERSECTION", [operand(first), operand(second)])
      end

      # `MV_UNION(first, second)`, the values in either, without duplicates. 9.4+
      # (preview).
      def self.mv_union(first : Operand, second : Operand) : String
        call("MV_UNION", [operand(first), operand(second)])
      end

      # `MV_DIFFERENCE(first, second)`, the values of *first* that are not in *second*.
      # 9.4+ (preview).
      def self.mv_difference(first : Operand, second : Operand) : String
        call("MV_DIFFERENCE", [operand(first), operand(second)])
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

      # Dense vector functions, and functions that prepare text for a model.
      #
      # A vector argument of the `v_` functions is a column name, an `Expression` or
      # an Array of numbers.
      #
      # ```
      # Elasticsearch::ESQL.from("books")
      #   .eval(similarity: F.v_cosine("embedding", [0.1, 0.2, 0.3]))
      #   .sort("similarity desc")
      # ```

      # `V_COSINE(left, right)`, the cosine similarity. 9.3+ (preview, GA in 9.4).
      def self.v_cosine(left : Operand | Array, right : Operand | Array) : String
        call("V_COSINE", [vector(left), vector(right)])
      end

      # `V_DOT_PRODUCT(left, right)`. 9.3+ (preview, GA in 9.4).
      def self.v_dot_product(left : Operand | Array, right : Operand | Array) : String
        call("V_DOT_PRODUCT", [vector(left), vector(right)])
      end

      # `V_HAMMING(left, right)`, the Hamming distance. 9.3+ (preview, GA in 9.4).
      def self.v_hamming(left : Operand | Array, right : Operand | Array) : String
        call("V_HAMMING", [vector(left), vector(right)])
      end

      # `V_L1_NORM(left, right)`, the L1 distance. 9.3+ (preview, GA in 9.4).
      def self.v_l1_norm(left : Operand | Array, right : Operand | Array) : String
        call("V_L1_NORM", [vector(left), vector(right)])
      end

      # `V_L2_NORM(left, right)`, the L2 (Euclidean) distance. 9.3+ (preview, GA in 9.4).
      def self.v_l2_norm(left : Operand | Array, right : Operand | Array) : String
        call("V_L2_NORM", [vector(left), vector(right)])
      end

      # `V_MAGNITUDE(input)`, the length of a vector. 9.5+ (preview).
      def self.v_magnitude(input : Operand | Array) : String
        call("V_MAGNITUDE", [vector(input)])
      end

      # `TO_DENSE_VECTOR(field)`, from numbers or a hexadecimal string. 9.2+ (preview).
      def self.to_dense_vector(field : Operand) : String
        call("TO_DENSE_VECTOR", [operand(field)])
      end

      # `TEXT_EMBEDDING(text, inference_id)`, the embedding of *text* from a
      # `text_embedding` inference endpoint. 9.3+ (preview, GA in 9.4). An
      # `Expression` must be a constant such as a parameter (`?text`), not a column
      # (every version).
      def self.text_embedding(text : String | Expression, inference_id : String) : String
        call("TEXT_EMBEDDING", [bound(text), ESQL.literal(inference_id)])
      end

      # `CHUNK(field[, chunking_settings])`, splitting text into a multivalue.
      # *chunking_settings* are named, such as
      # `{strategy: "word", max_chunk_size: 100, overlap: 10}`. `strategy` is required
      # whenever settings are given, and `max_chunk_size` for every strategy but
      # `none`. 9.3+ (preview).
      def self.chunk(field : Operand, chunking_settings : Hash | NamedTuple | Nil = nil) : String
        call("CHUNK", [operand(field)], chunking_settings)
      end

      # `TOP_SNIPPETS(field, query[, options])`, the parts of *field* that best match
      # the words of *query*. *options* are named, such as `{num_snippets: 3}`. 9.3+
      # (preview). An `Expression` as *query* must be a constant such as a parameter
      # (`?text`), not a column (from 9.4 on).
      def self.top_snippets(field : Operand, query : String | Expression, options : Hash | NamedTuple | Nil = nil) : String
        call("TOP_SNIPPETS", [operand(field), bound(query)], options)
      end

      private def self.vector(argument : Operand | Array) : String
        argument.is_a?(Array) ? ESQL.literal(argument) : operand(argument)
      end

      # End of the dense vector and model functions.

      private def self.windowed(function : String, field : Operand, window : String?) : String
        arguments = [operand(field)]
        arguments << time_span(window) if window
        call(function, arguments)
      end

      private def self.operand(argument : Operand) : String
        argument.is_a?(Expression) ? argument.text : ESQL.identifier(argument)
      end

      private def self.bound(value : Value | Expression) : String
        value.is_a?(Expression) ? value.text : ESQL.literal(value)
      end

      private def self.sort_order(function : String, order : String | Symbol) : String
        direction = order.to_s.downcase
        raise ArgumentError.new("#{function} order must be asc or desc") unless {"asc", "desc"}.includes?(direction)
        ESQL.literal(direction)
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
