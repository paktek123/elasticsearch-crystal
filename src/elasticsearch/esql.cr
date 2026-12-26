require "json"
require "./esql/functions"

module Elasticsearch
  # Builds ES|QL queries in code (for functions, see `ESQL::Functions`).
  #
  # ```
  # query = Elasticsearch::ESQL.from("employees").where("salary > ?").sort("emp_no DESC").limit(3)
  # client.esql.query({:query => query, :body => {"params" => [50_000]}})
  # ```
  #
  # Column, index and policy names are escaped or validated, and the values given to
  # `row`, `dissect` and `grok` are quoted. **Expression strings** (`where`, `eval`,
  # `stats` and its `by:`) are inserted as they are: never interpolate user input into
  # them, use `?` placeholders and the request's `params`, or `ESQL::Functions`, instead.
  #
  # Note that `row(a: str)` quotes a String, while `eval(a: str)` inserts it as an
  # expression. To group by a column the user chose, pass `by: ESQL.identifier(name)`.
  module ESQL
    # A column (or index) name.
    alias Name = String | Symbol

    # Reserved words that must be backticked when used as a name.
    private KEYWORDS = %w(and as asc by desc false first in info is last like metadata not null nulls on or rlike true where with)

    # Returns *name* as an ES|QL identifier, backticked unless it is safe without.
    def self.identifier(name : Name) : String
      name = name.to_s
      raise ArgumentError.new("An identifier cannot be empty") if name.empty?
      plain = name.split('.').all? do |part|
        part.matches?(/\A(?:[a-zA-Z][a-zA-Z0-9_]*|[_@][a-zA-Z0-9_]+)\z/) && !KEYWORDS.includes?(part.downcase)
      end
      plain ? name : "`#{name.gsub("`", "``")}`"
    end

    # Like `.identifier`, but `*` stays a wildcard (for `keep` and `drop`).
    protected def self.pattern(name : Name) : String
      name = name.to_s
      return identifier(name) unless name.includes?('*')
      return name if name.split('.').all?(&.matches?(/\A(?:[a-zA-Z*]|[_@](?=[a-zA-Z0-9_*]))[a-zA-Z0-9_*]*\z/))
      name.split('*').map { |part| part.empty? ? "" : "`#{part.gsub("`", "``")}`" }.join('*')
    end

    # Returns *value* as an ES|QL literal: a quoted string, number, boolean, `null`
    # or a non-empty array of those.
    def self.literal(value : String | Symbol) : String
      escaped = value.to_s.gsub({'\\' => "\\\\", '"' => "\\\"", '\n' => "\\n", '\r' => "\\r", '\t' => "\\t"})
      %("#{escaped}")
    end

    # :ditto:
    def self.literal(value : Int) : String
      value.to_s
    end

    # :ditto:
    def self.literal(value : Bool) : String
      value.to_s
    end

    # :ditto:
    def self.literal(value : Float) : String
      raise ArgumentError.new("ES|QL has no literal for #{value}") unless value.finite?
      value.to_s
    end

    # :ditto:
    def self.literal(value : Nil) : String
      "null"
    end

    # :ditto:
    def self.literal(value : Array) : String
      raise ArgumentError.new("ES|QL has no empty array literal") if value.empty?
      items = value.map do |item|
        raise ArgumentError.new("ES|QL arrays cannot be nested") if item.is_a?(Array)
        literal(item).as(String)
      end
      "[#{items.join(", ")}]"
    end

    # An index name, quoted if it cannot be written bare.
    protected def self.source(index : Name) : String
      index = index.to_s
      if index.empty? || index.includes?(',')
        raise ArgumentError.new("Invalid index name #{index.inspect}: pass each index separately")
      end
      part = %q((?:[^:"=|,\[\]()/ \t\r\n]|/(?![*/]))+)
      index.matches?(Regex.new("\\A(?:#{part}:)?#{part}(?:::#{part})?\\z")) ? index : literal(index)
    end

    # A `METADATA` field name. Backticks do not quote here, so the name is checked instead.
    private def self.metadata_field(name : Name) : String
      name = name.to_s
      unless name.matches?(/\A_[a-zA-Z0-9_]+(?:\.[a-zA-Z0-9_]+)*\z/)
        raise ArgumentError.new("Invalid metadata field #{name.inspect}: expected a name like _id")
      end
      name
    end

    # `FROM index, ... [METADATA field, ...]`
    def self.from(*indices : Name, metadata : Enumerable? = nil) : Query
      command = "FROM #{indices.map { |i| source(i) }.join(", ")}"
      if metadata
        fields = metadata.map { |f| metadata_field(f) }
        raise ArgumentError.new("from metadata: needs at least one field") if fields.empty?
        command += " METADATA #{fields.join(", ")}"
      end
      Query.new([command])
    end

    # `ROW column = literal, ...`
    def self.row(**columns) : Query
      row(columns)
    end

    # :ditto:
    def self.row(values : Hash) : Query
      row_of(values)
    end

    # :ditto:
    def self.row(values : NamedTuple) : Query
      row_of(values)
    end

    private def self.row_of(values) : Query
      raise ArgumentError.new("row needs at least one column") if values.size == 0
      columns = [] of String
      values.each { |name, value| columns << "#{identifier(name)} = #{literal(value)}" }
      Query.new(["ROW #{columns.join(", ")}"])
    end

    # `SHOW item`, such as `SHOW INFO`.
    def self.show(item : Name) : Query
      item = item.to_s
      raise ArgumentError.new("Invalid SHOW item #{item.inspect}") unless item.matches?(/\A[a-zA-Z]+\z/)
      Query.new(["SHOW #{item}"])
    end

    # An immutable query: every command returns a new `Query`. `#to_s` renders it.
    struct Query
      # :nodoc:
      def initialize(@commands : Array(String))
      end

      # `WHERE expression`; several expressions are parenthesized and joined with `AND`.
      def where(*expressions : String) : Query
        clause = expressions.size == 1 ? expressions.first : expressions.map { |e| "(#{e})" }.join(" AND ")
        add("WHERE #{clause}")
      end

      # `EVAL expression, ...`
      def eval(*expressions : String) : Query
        add("EVAL #{expressions.join(", ")}")
      end

      # `EVAL column = expression, ...`. A `String` is an expression; other values are literals.
      def eval(**columns) : Query
        eval(columns)
      end

      # :ditto:
      def eval(definitions : Hash) : Query
        raise ArgumentError.new("eval needs at least one column") if definitions.size == 0
        add("EVAL #{assignments(definitions)}")
      end

      # :ditto:
      def eval(definitions : NamedTuple) : Query
        raise ArgumentError.new("eval needs at least one column") if definitions.size == 0
        add("EVAL #{assignments(definitions)}")
      end

      # `STATS expression, ... [BY grouping, ...]`
      def stats(*expressions : String, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats(expressions.join(", "), by)
      end

      # `STATS column = expression, ... [BY grouping, ...]`
      def stats(*, by : String | Enumerable(String) | Nil = nil, **columns) : Query
        stats(columns, by: by)
      end

      # :ditto:
      def stats(definitions : Hash, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats(assignments(definitions), by)
      end

      # :ditto:
      def stats(definitions : NamedTuple, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats(assignments(definitions), by)
      end

      # `SORT column [ASC|DESC] [NULLS FIRST|LAST], ...`. Columns are names, not expressions.
      def sort(*columns : Name) : Query
        sort(columns.to_a)
      end

      # :ditto:
      def sort(columns : Enumerable) : Query
        terms = columns.map do |term|
          match = term.to_s.match(/\A(.*?)((?: +(?:asc|desc))?(?: +nulls +(?:first|last))?)\z/im).not_nil!
          "#{ESQL.identifier(match[1])}#{match[2]}"
        end
        list("SORT", terms)
      end

      # `KEEP column, ...`; `*` is a wildcard.
      def keep(*columns : Name) : Query
        keep(columns.to_a)
      end

      # :ditto:
      def keep(columns : Enumerable) : Query
        list("KEEP", columns.map { |c| ESQL.pattern(c) })
      end

      # `DROP column, ...`; `*` is a wildcard.
      def drop(*columns : Name) : Query
        drop(columns.to_a)
      end

      # :ditto:
      def drop(columns : Enumerable) : Query
        list("DROP", columns.map { |c| ESQL.pattern(c) })
      end

      # `RENAME old AS new, ...`
      def rename(**columns) : Query
        rename(columns)
      end

      # :ditto:
      def rename(names : Hash) : Query
        rename_all(names)
      end

      # :ditto:
      def rename(names : NamedTuple) : Query
        rename_all(names)
      end

      private def rename_all(names) : Query
        pairs = [] of String
        names.each { |old, new| pairs << "#{ESQL.identifier(old)} AS #{ESQL.identifier(new)}" }
        list("RENAME", pairs)
      end

      # `LIMIT rows`
      def limit(rows : Int) : Query
        raise ArgumentError.new("limit cannot be negative") if rows < 0
        add("LIMIT #{rows}")
      end

      # `ENRICH policy [ON field] [WITH field, ... | WITH new = field, ...]`
      def enrich(policy : String, on : Name? = nil, with fields : Enumerable | Hash | NamedTuple | Nil = nil) : Query
        unless policy.matches?(/\A(?:[^\\\/?"<>| ,#\t\r\n:()]+:)?[^\\\/?"<>| ,#\t\r\n:()]+\z/)
          raise ArgumentError.new("Invalid enrich policy name #{policy.inspect}")
        end
        command = "ENRICH #{policy}"
        command += " ON #{ESQL.identifier(on)}" if on
        case fields
        when Hash, NamedTuple
          raise ArgumentError.new("enrich with: needs at least one field") if fields.size == 0
          pairs = [] of String
          fields.each { |new, field| pairs << "#{ESQL.identifier(new)} = #{ESQL.identifier(field)}" }
          command += " WITH #{pairs.join(", ")}"
        when Enumerable
          names = fields.map { |f| ESQL.identifier(f) }
          raise ArgumentError.new("enrich with: needs at least one field") if names.empty?
          command += " WITH #{names.join(", ")}"
        end
        add(command)
      end

      # `DISSECT column "pattern" [APPEND_SEPARATOR="..."]`
      def dissect(input : Name, pattern : String, append_separator : String? = nil) : Query
        command = "DISSECT #{ESQL.identifier(input)} #{ESQL.literal(pattern)}"
        command += " APPEND_SEPARATOR=#{ESQL.literal(append_separator)}" if append_separator
        add(command)
      end

      # `GROK column "pattern"`
      def grok(input : Name, pattern : String) : Query
        add("GROK #{ESQL.identifier(input)} #{ESQL.literal(pattern)}")
      end

      # `MV_EXPAND column`
      def mv_expand(column : Name) : Query
        add("MV_EXPAND #{ESQL.identifier(column)}")
      end

      # `LOOKUP JOIN index ON field, ...` (8.18+ / 9.x; several fields need 9.2+).
      def lookup_join(index : Name, *, on : Name | Enumerable) : Query
        fields = on.is_a?(Name) ? [on] : on.to_a
        raise ArgumentError.new("lookup_join needs a field") if fields.empty?
        add("LOOKUP JOIN #{ESQL.source(index)} ON #{fields.map { |f| ESQL.identifier(f) }.join(", ")}")
      end

      # The ES|QL text, one command per line.
      def to_s(io : IO) : Nil
        @commands.join(io, "\n| ")
      end

      # Serializes as the query string, so a `Query` can be used in a request body.
      def to_json(json : JSON::Builder) : Nil
        json.string(to_s)
      end

      # Immutable, so there is nothing to copy (used by `Hash#clone`).
      def clone : Query
        self
      end

      private def add(command : String) : Query
        Query.new(@commands + [command])
      end

      private def list(command : String, items) : Query
        items = items.to_a
        raise ArgumentError.new("#{command} needs at least one column") if items.empty?
        add("#{command} #{items.join(", ")}")
      end

      private def assignments(definitions) : String
        pairs = [] of String
        definitions.each do |name, value|
          pairs << "#{ESQL.identifier(name)} = #{value.is_a?(String) ? value : ESQL.literal(value)}"
        end
        pairs.join(", ")
      end

      private def add_stats(aggregations : String, by : String | Enumerable(String) | Nil) : Query
        raise ArgumentError.new("stats by: cannot be blank") if by.is_a?(String) && by.blank?
        groups = by.is_a?(String) ? by : by.try(&.join(", ")).presence
        raise ArgumentError.new("stats needs an aggregation or by:") if aggregations.empty? && !groups
        command = aggregations.empty? ? "STATS" : "STATS #{aggregations}"
        command += " BY #{groups}" if groups
        add(command)
      end
    end
  end
end
