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
  # `row`, `dissect`, `grok`, `rerank`, `set`, `WITH` maps and `user_agent` and `ip_location` options are quoted. **Expression strings**
  # (`where`, `eval`, `stats`, `inline_stats`, `by:`, the prompt of `completion`, a String
  # `query_vector:` of `mmr` and the input of `uri_parts`, `registered_domain`, `user_agent`
  # and `ip_location`) are inserted as they are: never interpolate user
  # input into them, use `?` placeholders and the request's `params`, or `ESQL::Functions`, instead.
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

    # A map such as `{"rank_constant": 20}`; values are literals or nested maps.
    protected def self.map(entries : Hash | NamedTuple) : String
      pairs = [] of String
      entries.each do |key, value|
        rendered = value.is_a?(Hash) || value.is_a?(NamedTuple) ? map(value) : literal(value)
        pairs << "#{literal(key.to_s)}: #{rendered}"
      end
      "{#{pairs.join(", ")}}"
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
      source_command("FROM", indices, metadata)
    end

    # `TS index, ... [METADATA field, ...]` for time series indices
    # (9.2+ preview, 9.4+ GA).
    def self.ts(*indices : Name, metadata : Enumerable? = nil) : Query
      source_command("TS", indices, metadata)
    end

    # `PROMQL [option=value ...] [name=](expression)` runs a PromQL query on time
    # series indices (9.4+ preview, 9.5+ GA; `time:` needs 9.5+). **The PromQL
    # *expression* is inserted as it is**: never interpolate user input into it.
    #
    # *name* names the value column, which is otherwise named after the expression.
    # *index* is one index or several (the server default is `metrics-*`). *start*,
    # *end* and *time* take a `Time`, a String or a Unix timestamp in seconds. *step*
    # and *scrape_interval* take a PromQL duration such as `5m`, or whole seconds.
    # *start* and *end* go together, *step* excludes *buckets*, and *time* (an instant
    # query) excludes all four.
    #
    # ```
    # Elasticsearch::ESQL.promql("sum by (host) (rate(requests))", name: "rps", index: "metrics-*", step: "5m")
    # ```
    def self.promql(expression : String, *, name : Name? = nil, index : Name | Enumerable | Nil = nil,
                    step : String | Number | Nil = nil, buckets : Int? = nil,
                    start : Time | String | Number | Nil = nil, end end_time : Time | String | Number | Nil = nil,
                    time : Time | String | Number | Nil = nil,
                    scrape_interval : String | Number | Nil = nil) : Query
      raise ArgumentError.new("promql needs an expression") if expression.blank?
      if time && (start || end_time || step || buckets)
        raise ArgumentError.new("promql time: cannot be combined with start:, end:, step: or buckets:")
      end
      raise ArgumentError.new("promql takes both start: and end:, or neither") if start.nil? != end_time.nil?
      raise ArgumentError.new("promql takes step: or buckets:, not both") if step && buckets
      raise ArgumentError.new("promql buckets: must be positive") if buckets && buckets <= 0

      command = "PROMQL"
      if index
        indices = index.is_a?(Name) ? [index] : index.to_a
        raise ArgumentError.new("promql index: needs at least one index") if indices.empty?
        command += " index=#{indices.map { |i| source(i) }.join(",")}"
      end
      command += " step=#{promql_duration("step", step)}" if step
      command += " buckets=#{buckets}" if buckets
      command += " start=#{promql_time("start", start)}" if start
      command += " end=#{promql_time("end", end_time)}" if end_time
      command += " time=#{promql_time("time", time)}" if time
      command += " scrape_interval=#{promql_duration("scrape_interval", scrape_interval)}" if scrape_interval
      command += " "
      command += "#{promql_name(name)}=" if name
      Query.new(["#{command}(#{expression})"])
    end

    # A positive PromQL duration (units from longest to shortest) or number of seconds.
    private def self.promql_duration(option : String, value : String | Number) : String
      text = value.to_s
      valid = case value
              when Int then value > 0
              when String
                text.matches?(/[1-9]/) && text.matches?(/\A(?:[0-9]+|(?:[0-9]+y)?(?:[0-9]+w)?(?:[0-9]+d)?(?:[0-9]+h)?(?:[0-9]+m)?(?:[0-9]+s)?(?:[0-9]+ms)?)\z/)
              else
                false
              end
      unless valid
        raise ArgumentError.new("Invalid promql #{option}: #{value.inspect}, expected a duration such as 5m or a number of seconds")
      end
      text
    end

    private def self.promql_time(option : String, value : Time | String | Number) : String
      case value
      in Time
        literal(value.to_rfc3339(fraction_digits: value.nanosecond == 0 ? 0 : 3))
      in String
        literal(value)
      in Number
        unless value.is_a?(Int) || value.is_a?(Float) && value.finite?
          raise ArgumentError.new("Invalid promql #{option}: #{value.inspect}")
        end
        value.to_s
      end
    end

    # A dotted name is valid bare in other commands, but not as a `PROMQL` result name.
    private def self.promql_name(name : Name) : String
      rendered = identifier(name)
      rendered.includes?('.') && !rendered.starts_with?('`') ? "`#{rendered}`" : rendered
    end

    private def self.source_command(keyword : String, indices, metadata : Enumerable?) : Query
      command = "#{keyword} #{indices.map { |i| source(i) }.join(", ")}"
      if metadata
        fields = metadata.map { |f| metadata_field(f) }
        raise ArgumentError.new("#{keyword.downcase} metadata: needs at least one field") if fields.empty?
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

    # Starts a branch for `Query#fork`; add processing commands to it (9.1+ preview, 9.4+ GA).
    #
    # ```
    # Elasticsearch::ESQL.branch.where(%(title : "crystal")).sort("_score DESC").limit(10)
    # ```
    def self.branch : Query
      Query.new([] of String, branch: true)
    end

    # An immutable query: every command returns a new `Query`. `#to_s` renders it.
    struct Query
      # :nodoc:
      def initialize(@commands : Array(String), @directives : Array(String) = [] of String,
                     @branch : Bool = false)
      end

      # `SET name = value;` query settings, such as `time_zone`, `unmapped_fields` or
      # `approximation` (9.3+ preview, 9.4+ GA; individual settings have their own
      # minimum version). Values are literals, or a map. Directives render before the
      # source command, wherever `set` is called in the chain.
      #
      # ```
      # Elasticsearch::ESQL.from("logs").set(time_zone: "+05:00").limit(10)
      # ```
      def set(**settings) : Query
        set(settings)
      end

      # :ditto:
      def set(settings : Hash) : Query
        set_all(settings)
      end

      # :ditto:
      def set(settings : NamedTuple) : Query
        set_all(settings)
      end

      private def set_all(settings) : Query
        raise ArgumentError.new("A branch cannot have SET directives") if @branch
        raise ArgumentError.new("set needs at least one setting") if settings.size == 0
        directives = @directives.dup
        settings.each do |name, value|
          name = name.to_s
          unless name.matches?(/\A[a-zA-Z_][a-zA-Z0-9_]*\z/)
            raise ArgumentError.new("Invalid setting name #{name.inspect}")
          end
          rendered = case value
                     when Hash, NamedTuple             then ESQL.map(value)
                     when String, Symbol, Number, Bool then ESQL.literal(value)
                     else
                       raise ArgumentError.new("Invalid value for setting #{name}: #{value.inspect}")
                     end
          directives << "SET #{name} = #{rendered};"
        end
        Query.new(@commands, directives, @branch)
      end

      # `FORK (branch) (branch) ...`: runs each branch on the rows so far and combines
      # the results, adding a `_fork` column (9.1+ preview, 9.4+ GA). Takes 1 to 8
      # branches made with `ESQL.branch`, and can be used once in a query.
      def fork(*branches : Query) : Query
        fork(branches.to_a)
      end

      # :ditto:
      def fork(branches : Enumerable(Query)) : Query
        branches = branches.to_a
        raise ArgumentError.new("fork needs 1 to 8 branches") unless 1 <= branches.size <= 8
        if forked? || branches.any?(&.forked?)
          raise ArgumentError.new("A query can only have one fork")
        end
        add("FORK #{branches.map { |b| "(#{b.to_branch})" }.join(" ")}")
      end

      protected def forked? : Bool
        @commands.any?(&.starts_with?("FORK "))
      end

      protected def to_branch : String
        raise ArgumentError.new("fork takes branches made with ESQL.branch") unless @branch
        raise ArgumentError.new("A fork branch cannot be empty") if @commands.empty?
        @commands.join(" | ")
      end

      # `FUSE [method] [SCORE BY column] [GROUP BY column] [KEY BY column, ...] [WITH {...}]`
      # merges the rows of `fork` branches and scores them again (9.2+ preview, 9.5+ GA).
      # Needs a paid or trial license. *method* is `rrf` (the server default) or `linear`. The source needs
      # `metadata: ["_id", "_index", "_score"]` unless other columns are given.
      def fuse(method : String | Symbol | Nil = nil, *, score_by : Name? = nil, group_by : Name? = nil,
               key_by : Name | Enumerable | Nil = nil, with options : Hash | NamedTuple | Nil = nil) : Query
        command = "FUSE"
        if method
          name = method.to_s.downcase
          raise ArgumentError.new("fuse method must be rrf or linear") unless {"rrf", "linear"}.includes?(name)
          command += " #{name.upcase}"
        end
        command += " SCORE BY #{ESQL.identifier(score_by)}" if score_by
        command += " GROUP BY #{ESQL.identifier(group_by)}" if group_by
        command += " KEY BY #{column_list("fuse key_by:", key_by)}" if key_by
        add(command + with_clause(options))
      end

      # `RERANK [column =] "query" ON field, ... [WITH {...}]` scores rows again with an
      # inference model, into `_score` unless *column* is given (9.2+ preview, 9.4+ GA;
      # `timeout:` needs 9.5+). *query* is text, not an expression.
      def rerank(query : String, *, on : Name | Enumerable, inference_id : String? = nil,
                 column : Name? = nil, timeout : String? = nil) : Query
        command = "RERANK "
        command += "#{ESQL.identifier(column)} = " if column
        command += "#{ESQL.literal(query)} ON #{column_list("rerank on:", on)}"
        add(command + with_clause(inference_options(inference_id, timeout)))
      end

      # `COMPLETION [column =] prompt WITH {...}` sends each row's *prompt* to an LLM,
      # into `completion` unless *column* is given (9.2+ preview, 9.3+ GA; `timeout:`
      # needs 9.5+). *prompt* is an expression, as in `eval`.
      def completion(prompt : String, *, inference_id : String, column : Name? = nil,
                     timeout : String? = nil) : Query
        command = "COMPLETION "
        command += "#{ESQL.identifier(column)} = " if column
        add(command + prompt + with_clause(inference_options(inference_id, timeout)))
      end

      # `MMR [query_vector] ON field LIMIT limit [WITH {"lambda": value}]` keeps a diverse
      # set of rows, judged by a `dense_vector` *field* (9.4+ preview). An Array
      # *query_vector* is a literal and a String is an expression (use `ESQL.literal`
      # for an encoded vector). *lambda* is between 0 and 1.
      def mmr(field : Name, *, limit : Int, query_vector : Array | String | Nil = nil,
              lambda : Number? = nil) : Query
        raise ArgumentError.new("mmr limit cannot be negative") if limit < 0
        if lambda && !(0 <= lambda <= 1)
          raise ArgumentError.new("mmr lambda must be between 0 and 1")
        end
        command = "MMR "
        case query_vector
        when String then command += "#{query_vector} "
        when Array  then command += "#{ESQL.literal(query_vector)} "
        end
        command += "ON #{ESQL.identifier(field)} LIMIT #{limit}"
        add(command + with_clause(lambda ? {"lambda" => lambda} : nil))
      end

      # `HIGHLIGHT [prefix = "p"] [query] [ON field, ... | ON *] [WITH {...}]` adds
      # highlighted fragments of text fields as `highlight_<field>` columns, or
      # `<prefix><field>` (9.6+).
      #
      # A String *query* is quoted, as query string syntax. To use a full-text function,
      # pass an `ESQL::Functions::Expression`, which is inserted as it is. Without a
      # *query*, the server reuses the full-text conditions of an earlier `where`.
      # *on* is one field, a list, or `"*"` for every text and keyword field.
      #
      # ```
      # F = Elasticsearch::ESQL::Functions
      #
      # Elasticsearch::ESQL.from("books").highlight(user_input, on: "title")
      # Elasticsearch::ESQL.from("books")
      #   .highlight(F.expression(F.match("title", user_input)), on: "title")
      # ```
      def highlight(query : String | Functions::Expression | Nil = nil, *, on : Name | Enumerable | Nil = nil,
                    prefix : String? = nil, with options : Hash | NamedTuple | Nil = nil) : Query
        command = "HIGHLIGHT"
        command += " prefix = #{ESQL.literal(prefix)}" if prefix
        case query
        when String                then command += " #{ESQL.literal(query)}"
        when Functions::Expression then command += " #{query.text}"
        end
        if on
          fields = on.is_a?(Name) ? [on] : on.to_a
          wildcard = fields.map(&.to_s) == ["*"]
          command += " ON #{wildcard ? "*" : column_list("highlight on:", fields)}"
        end
        add(command + with_clause(options))
      end

      # `DENSE_VECTOR input, ...`, `DENSE_VECTOR output = input` (with `as:`) or
      # `DENSE_VECTOR suffix = "s" ON input, ...` embeds text or image columns with an
      # inference endpoint (9.6+ preview). The vectors go into `<input>_dense_vector`
      # unless `as:` (one input only) or `suffix:` is given. *type* is `text` (the
      # server default) or `image`.
      def dense_vector(*inputs : Name, as output : Name? = nil, suffix : String? = nil,
                       inference_id : String? = nil, type : String | Symbol | Nil = nil,
                       timeout : String? = nil) : Query
        dense_vector(inputs.to_a, as: output, suffix: suffix, inference_id: inference_id,
          type: type, timeout: timeout)
      end

      # :ditto:
      def dense_vector(inputs : Enumerable = [] of String, *, as output : Name? = nil,
                       suffix : String? = nil, inference_id : String? = nil,
                       type : String | Symbol | Nil = nil, timeout : String? = nil) : Query
        names = inputs.to_a
        columns = column_list("dense_vector", names)
        raise ArgumentError.new("dense_vector takes as: or suffix:, not both") if output && suffix
        raise ArgumentError.new("dense_vector as: takes one input column") if output && names.size > 1
        command = "DENSE_VECTOR "
        command += "#{ESQL.identifier(output)} = " if output
        command += "suffix = #{ESQL.literal(suffix)} ON " if suffix
        options = inference_options(inference_id, timeout)
        options["type"] = type.to_s if type
        add(command + columns + with_clause(options))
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
        add_stats("STATS", expressions.join(", "), by)
      end

      # `STATS column = expression, ... [BY grouping, ...]`
      def stats(*, by : String | Enumerable(String) | Nil = nil, **columns) : Query
        stats(columns, by: by)
      end

      # :ditto:
      def stats(definitions : Hash, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats("STATS", assignments(definitions), by)
      end

      # :ditto:
      def stats(definitions : NamedTuple, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats("STATS", assignments(definitions), by)
      end

      # `INLINE STATS expression, ... [BY grouping, ...]`: like `stats`, but keeps the
      # input rows and appends the results as columns (9.2+ preview, 9.3+ GA). Unlike
      # `stats`, it needs at least one aggregation, even with `by:`.
      def inline_stats(*expressions : String, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats("INLINE STATS", expressions.join(", "), by)
      end

      # :ditto:
      def inline_stats(*, by : String | Enumerable(String) | Nil = nil, **columns) : Query
        inline_stats(columns, by: by)
      end

      # :ditto:
      def inline_stats(definitions : Hash, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats("INLINE STATS", assignments(definitions), by)
      end

      # :ditto:
      def inline_stats(definitions : NamedTuple, by : String | Enumerable(String) | Nil = nil) : Query
        add_stats("INLINE STATS", assignments(definitions), by)
      end

      # `CHANGE_POINT value [ON key] [AS type, pvalue] [BY grouping, ...]`; `as:` takes
      # both output column names, and `by:` expressions are inserted as they are.
      # Needs a platinum or trial license. 8.19 (experimental) and 9.1+ (preview),
      # 9.2+ GA; `by:` needs 9.5+.
      def change_point(value : Name, *, on : Name? = nil, as output : {Name, Name}? = nil,
                       by : String | Enumerable(String) | Nil = nil) : Query
        command = "CHANGE_POINT #{ESQL.identifier(value)}"
        command += " ON #{ESQL.identifier(on)}" if on
        command += " AS #{ESQL.identifier(output[0])}, #{ESQL.identifier(output[1])}" if output
        groups = groupings("change_point", by)
        command += " BY #{groups}" if groups
        add(command)
      end

      # `SAMPLE probability`: keeps each row with that probability, between 0 and 1,
      # exclusive (8.19 experimental, 9.1+ preview, 9.5+ GA).
      def sample(probability : Float) : Query
        unless probability > 0 && probability < 1
          raise ArgumentError.new("sample probability must be between 0 and 1, exclusive")
        end
        add("SAMPLE #{ESQL.literal(probability)}")
      end

      # `TS_COLLAPSE`: turns the output of `ESQL.promql` into one row per series, with
      # multi-valued value and `step` columns (9.5+ preview). The server only accepts it
      # directly after `PROMQL`.
      def ts_collapse : Query
        add("TS_COLLAPSE")
      end

      # `METRICS_INFO`: one row per metric of a `ts` query (9.4+).
      def metrics_info : Query
        add("METRICS_INFO")
      end

      # `TS_INFO`: one row per metric and time series of a `ts` query (9.4+).
      def ts_info : Query
        add("TS_INFO")
      end

      # `URI_PARTS prefix = expression` splits a URI into `prefix.*` columns (9.4+ preview).
      # Put parentheses around *expression* if it uses an operator.
      def uri_parts(prefix : Name, expression : String) : Query
        add("URI_PARTS #{ESQL.identifier(prefix)} = #{expression}")
      end

      # `REGISTERED_DOMAIN prefix = expression` splits a domain name into `prefix.*`
      # columns (9.4+ preview).
      # Put parentheses around *expression* if it uses an operator.
      def registered_domain(prefix : Name, expression : String) : Query
        add("REGISTERED_DOMAIN #{ESQL.identifier(prefix)} = #{expression}")
      end

      # `USER_AGENT prefix = expression [WITH {option: value, ...}]` parses a user agent
      # string into `prefix.*` columns (9.4+ preview).
      # Put parentheses around *expression* if it uses an operator.
      def user_agent(prefix : Name, expression : String, *, regex_file : String? = nil,
                     extract_device_type : Bool? = nil, properties : Array(String)? = nil) : Query
        options = [] of String
        options << %("regex_file": #{ESQL.literal(regex_file)}) if regex_file
        options << %("extract_device_type": #{extract_device_type}) unless extract_device_type.nil?
        options << %("properties": #{ESQL.literal(properties)}) if properties
        command = "USER_AGENT #{ESQL.identifier(prefix)} = #{expression}"
        command += " WITH { #{options.join(", ")} }" unless options.empty?
        add(command)
      end

      # `IP_LOCATION prefix = expression [WITH {option: value, ...}]` adds the location of
      # an IP address as `prefix.*` columns (9.5+ preview). *expression* is inserted as
      # it is; put parentheses around it if it uses an operator.
      def ip_location(prefix : Name, expression : String, *, database_file : String? = nil,
                      properties : Array(String)? = nil, first_only : Bool? = nil) : Query
        options = [] of String
        options << %("database_file": #{ESQL.literal(database_file)}) if database_file
        options << %("properties": #{ESQL.literal(properties)}) if properties
        options << %("first_only": #{first_only}) unless first_only.nil?
        command = "IP_LOCATION #{ESQL.identifier(prefix)} = #{expression}"
        command += " WITH { #{options.join(", ")} }" unless options.empty?
        add(command)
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

      # `LIMIT rows [BY grouping, ...]`; with `by:`, keeps up to *rows* rows per group
      # (9.4+ preview, 9.6+ GA). `by:` expressions are inserted as they are.
      def limit(rows : Int, *, by : String | Enumerable(String) | Nil = nil) : Query
        raise ArgumentError.new("limit cannot be negative") if rows < 0
        command = "LIMIT #{rows}"
        groups = groupings("limit", by)
        command += " BY #{groups}" if groups
        add(command)
      end

      # `DEDUP`: removes rows that are duplicates across all columns (9.6+ preview).
      def dedup : Query
        add("DEDUP")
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

      # The ES|QL text: any `SET` directives, then one command per line.
      def to_s(io : IO) : Nil
        @directives.each { |directive| io << directive << '\n' }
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
        Query.new(@commands + [command], @directives, @branch)
      end

      private def column_list(method : String, columns : Name | Enumerable) : String
        names = columns.is_a?(Name) ? [columns] : columns.to_a
        raise ArgumentError.new("#{method} needs at least one column") if names.empty?
        names.map { |name| ESQL.identifier(name) }.join(", ")
      end

      private def inference_options(inference_id : String?, timeout : String?) : Hash(String, String)
        options = {} of String => String
        options["inference_id"] = inference_id if inference_id
        options["timeout"] = timeout if timeout
        options
      end

      private def with_clause(options : Hash | NamedTuple | Nil) : String
        options && options.size > 0 ? " WITH #{ESQL.map(options)}" : ""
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

      private def groupings(method : String, by : String | Enumerable(String) | Nil) : String?
        raise ArgumentError.new("#{method} by: cannot be blank") if by.is_a?(String) && by.blank?
        by.is_a?(String) ? by : by.try(&.join(", ")).presence
      end

      private def add_stats(keyword : String, aggregations : String, by : String | Enumerable(String) | Nil) : Query
        method = keyword.downcase.tr(" ", "_")
        groups = groupings(method, by)
        if keyword == "INLINE STATS" && aggregations.empty?
          raise ArgumentError.new("#{method} needs an aggregation")
        end
        raise ArgumentError.new("#{method} needs an aggregation or by:") if aggregations.empty? && !groups
        command = aggregations.empty? ? keyword : "#{keyword} #{aggregations}"
        command += " BY #{groups}" if groups
        add(command)
      end
    end
  end
end
