require "json"
require "yaml"
require "../../src/elasticsearch/errors"

# Offline engine for the YAML API tests shared by the Elasticsearch clients:
# https://github.com/elastic/elasticsearch-clients-tests
module Elasticsearch::YamlRunner
  alias Args = Hash(String, JSON::Any)

  class Failure < Exception; end

  record Result, name : String, error : String?

  # `skipped` is the reason why a whole file was not run, and `results` is then empty.
  record Report, skipped : String?, results : Array(Result)

  CATCHES = {
    "missing"      => Elasticsearch::NotFoundError,
    "conflict"     => Elasticsearch::ConflictError,
    "bad_request"  => Elasticsearch::BadRequestError,
    "unauthorized" => Elasticsearch::AuthenticationError,
    "forbidden"    => Elasticsearch::AuthorizationError,
  }

  # A `catch` that is a bare error type, such as `resource_not_found_exception`.
  ERROR_TYPE = /\A\w+_exception\z/

  # `dispatch` maps API names such as "indices.create" to a handler returning the
  # response body. Handlers are called with the `client` given here.
  class Runner(C)
    def initialize(@client : C, @dispatch : Hash(String, Proc(C, Args, JSON::Any)))
      @stash = {} of String => JSON::Any
      @response = JSON::Any.new(nil)
    end

    # Runs `setup`, the test and `teardown` for each named test of the file, each
    # time with an empty stash. `teardown` runs even when `setup` or the test fails.
    def run(path : String) : Report
      setup = teardown = JSON::Any.new([] of JSON::Any)
      tests = [] of {String, JSON::Any}
      load(path).each do |document|
        document.as_h.each do |name, value|
          case name
          when "requires"
            if reason = skip_reason(value)
              return Report.new(reason, [] of Result)
            end
          when "setup"    then setup = value
          when "teardown" then teardown = value
          else                 tests << {name, value}
          end
        end
      end
      raise Failure.new("#{path}: no tests found") if tests.empty?

      results = tests.map do |(name, steps)|
        @stash.clear
        @response = JSON::Any.new(nil)
        errors = [] of String
        attempt(errors, "setup") { run_steps(setup) }
        attempt(errors, "test") do
          raise Failure.new("no steps") if step_list(steps).empty?
          run_steps(steps)
        end if errors.empty?
        attempt(errors, "teardown") { run_steps(teardown) }
        Result.new(name, errors.empty? ? nil : "#{path}: #{name.inspect}: #{errors.join("; ")}")
      end
      Report.new(nil, results)
    end

    private def load(path : String) : Array(JSON::Any)
      YAML.parse_all(File.read(path)).reject(&.raw.nil?).map { |document| convert(document) }
    rescue ex : YAML::ParseException | Failure
      raise Failure.new("#{path}: #{ex.message}")
    end

    private def attempt(errors : Array(String), section : String, &)
      yield
    rescue ex
      errors << "#{section}: #{ex.message || ex.class.name}"
    end

    private def skip_reason(requires : JSON::Any) : String?
      return "requires.stack is false" if requires["stack"]?.try(&.raw) == false
      requires["feature_flag"]?.try { |flag| "requires feature flag #{flag}" }
    end

    private def run_steps(steps : JSON::Any)
      step_list(steps).each do |step|
        fail("a step must have exactly one key: #{step.to_json}") unless step.as_h.size == 1
        kind, value = step.as_h.first
        case kind
        when "skip"                   then check_skip(value)
        when "do"                     then run_do(value.as_h)
        when "match"                  then each_pair(value) { |path, expected| match(path, substitute(expected)) }
        when "length"                 then each_pair(value) { |path, expected| length(path, substitute(expected)) }
        when "set"                    then each_pair(value) { |path, name| @stash[name.as_s] = fetch(path) }
        when "is_true"                then is_true(value.as_s)
        when "is_false"               then fail("is_false #{value}: value is #{describe(lookup(value.as_s))}") if truthy?(lookup(value.as_s))
        when "gt", "gte", "lt", "lte" then each_pair(value) { |path, expected| compare(kind, path, substitute(expected)) }
        when "contains"               then each_pair(value) { |path, expected| contains(path, substitute(expected)) }
        when "exists"                 then fail("exists #{value}: path not found in #{@response.to_json}") unless lookup(value.as_s)
        else                               fail("unknown step #{kind.inspect}")
        end
      end
    end

    # A `skip` step may only ask for `allowed_warnings`, which needs nothing here:
    # warnings never fail a request.
    private def check_skip(value : JSON::Any)
      fail("unknown step \"skip\" with #{value.to_json}") unless value.as_h? == {"features" => JSON::Any.new("allowed_warnings")}
    end

    private def step_list(steps : JSON::Any) : Array(JSON::Any)
      steps.as_a? || fail("must be a list of steps, got #{steps.to_json}")
    end

    private def run_do(step : Hash(String, JSON::Any))
      step = step.dup
      expected = step.delete("catch").try(&.as_s)
      headers = step.delete("headers")
      fail("`do` must name exactly one API, got #{step.keys}") unless step.size == 1
      api, args = step.first
      handler = @dispatch[api]? || fail("API #{api.inspect} is not in the dispatch table")
      arguments = args.raw.nil? ? Args.new : substitute(args).as_h
      return @response = call(handler, arguments, headers) unless expected

      pattern = regex(expected)
      error_class = CATCHES[expected]?
      error_type = expected if ERROR_TYPE.matches?(expected)
      fail("unsupported catch #{expected.inspect}") unless pattern || error_class || error_type
      begin
        call(handler, arguments, headers)
      rescue ex : Elasticsearch::ApiError
        body = ex.body
        matched = if pattern
                    pattern.matches?("#{ex.message} #{body.to_json}")
                  elsif error_class
                    ex.class == error_class
                  else
                    ex.error_type == error_type
                  end
        fail("#{api}: expected catch #{expected}, got #{ex.class}: #{ex.message}") unless matched
        return @response = body.is_a?(JSON::Any) ? body : JSON::Any.new(body)
      end
      fail("#{api}: expected catch #{expected}, but no error was raised")
    end

    # Calls the handler. `headers` from the `do` step apply to this request only,
    # through a child client that is closed afterwards.
    private def call(handler : Proc(C, Args, JSON::Any), arguments : Args, headers : JSON::Any?) : JSON::Any
      return handler.call(@client, arguments) unless headers
      values = substitute(headers).as_h.to_h { |name, value| {name, value.as_s? || value.to_json} }
      client = @client
      if client.responds_to?(:with_options)
        child = client.with_options(headers: values)
        begin
          handler.call(child, arguments)
        ensure
          child.close if child.responds_to?(:close)
        end
      else
        fail("`headers` is not supported by this client")
      end
    end

    private def each_pair(value : JSON::Any, &)
      fail("expected a non-empty mapping, got #{value.to_json}") if value.as_h.empty?
      value.as_h.each { |path, expected| yield path, expected }
    end

    private def match(path : String, expected : JSON::Any)
      actual = fetch(path)
      # As in the upstream runners, `match` regexes ignore whitespace and allow comments
      matched = if pattern = expected.as_s?.try { |s| regex(s, Regex::Options::EXTENDED) }
                  actual.as_s?.try { |s| pattern.matches?(s) }
                else
                  actual == expected
                end
      fail("match #{path.inspect}: expected #{expected.to_json}, got #{actual.to_json}") unless matched
    end

    private def length(path : String, expected : JSON::Any)
      actual = fetch(path)
      size = case raw = actual.raw
             when String, Array, Hash then raw.size
             end
      fail("length #{path.inspect}: expected #{expected.to_json}, got #{actual.to_json}") unless size == expected.raw
    end

    # `gt`, `gte`, `lt` and `lte`: integers and floats may be mixed.
    private def compare(kind : String, path : String, expected : JSON::Any)
      actual = fetch(path)
      left = number(actual)
      right = number(expected)
      unless left && right
        fail("#{kind} #{path.inspect}: expected two numbers, got #{actual.to_json} and #{expected.to_json}")
      end
      passed = case kind
               when "gt"  then left > right
               when "gte" then left >= right
               when "lt"  then left < right
               else            left <= right
               end
      fail("#{kind} #{path.inspect}: #{actual.to_json} is not #{kind} #{expected.to_json}") unless passed
    end

    private def number(value : JSON::Any) : (Int64 | Float64)?
      case raw = value.raw
      when Int64, Float64 then raw
      end
    end

    # A list has an item with at least the expected fields, or a string contains the text.
    private def contains(path : String, expected : JSON::Any)
      actual = fetch(path)
      found = case raw = actual.raw
              when Array  then raw.any? { |item| covers?(item, expected) }
              when String then expected.as_s?.try { |text| raw.includes?(text) }
              end
      fail("contains #{path.inspect}: expected #{expected.to_json} in #{actual.to_json}") unless found
    end

    private def covers?(actual : JSON::Any, expected : JSON::Any) : Bool
      fields = expected.as_h?
      values = actual.as_h?
      return actual == expected unless fields && values
      fields.all? { |key, value| values.has_key?(key) && covers?(values[key], value) }
    end

    private def regex(value : String, options = Regex::Options::None) : Regex?
      source = value.strip
      Regex.new(source[1...-1], options) if source.size > 1 && source.starts_with?('/') && source.ends_with?('/')
    end

    # The value at a dotted path (`\.` is a literal dot), or nil when there is none.
    # An empty path is the whole response. A path starting with `$name` is looked
    # up in that stashed value (`$body` is the response) instead of the response.
    private def lookup(path : String) : JSON::Any?
      return @response if path.empty?
      segments = path.split(/(?<!\\)\./)
      # As in the upstream runners, a trailing dot is ignored (some tests have one).
      segments.pop if segments.size > 1 && segments.last.empty?
      root = @response
      if name = variable(segments.first)
        root = stashed(name)
        segments.shift
      end
      segments.reduce(root.as(JSON::Any?)) do |node, segment|
        key = interpolate(segment.gsub("\\.", "."))
        case raw = node.try(&.raw)
        when Hash  then raw[key]?
        when Array then key.to_i?.try { |index| raw[index]? }
        end
      end
    end

    private def fetch(path : String) : JSON::Any
      lookup(path) || fail("path #{path.inspect} not found in #{@response.to_json}")
    end

    # Besides truthy values, `is_true` accepts the string "0" (such as a shard number
    # from `cat`) and, for the whole response, the empty body of a successful call.
    private def is_true(path : String)
      value = lookup(path)
      return if truthy?(value) || value.try(&.raw) == "0"
      return if (path.empty? || path == "$body") && value.try(&.raw) == ""
      fail("is_true #{path}: value is #{describe(value)}")
    end

    private def truthy?(value : JSON::Any?) : Bool
      raw = value.try(&.raw)
      # Elasticsearch returns some booleans and numbers, such as index settings, as strings
      return !{"", "0", "false"}.includes?(raw.downcase) if raw.is_a?(String)
      !(raw.nil? || raw == false || raw == 0)
    end

    private def describe(value : JSON::Any?) : String
      value ? value.to_json : "missing"
    end

    # Replaces `$name` and `${name}` with stashed values. A string that is only a
    # variable keeps the type of the stashed value.
    private def substitute(value : JSON::Any) : JSON::Any
      case raw = value.raw
      when Array then JSON::Any.new(raw.map { |item| substitute(item) })
      when Hash  then JSON::Any.new(raw.to_h { |key, item| {interpolate(key), substitute(item)} })
      when String
        if name = variable(raw)
          stashed(name)
        else
          JSON::Any.new(interpolate(raw))
        end
      else value
      end
    end

    # The name when the whole text is `$name` or `${name}`.
    private def variable(text : String) : String?
      text.match(/\A\$(?:\{(\w+)\}|(\w+))\z/).try { |found| found[1]? || found[2] }
    end

    private def interpolate(text : String) : String
      text.gsub(/\$(?:\{(\w+)\}|([a-zA-Z_]\w*))/) do |_, found|
        value = stashed(found[1]? || found[2])
        value.as_s? || value.to_json
      end
    end

    private def stashed(name : String) : JSON::Any
      return @response if name == "body"
      @stash[name]? || fail("$#{name} is not in the stash")
    end

    private def convert(value : YAML::Any) : JSON::Any
      case raw = value.raw
      when Hash                              then JSON::Any.new(raw.to_h { |key, item| {key.to_s, convert(item)} })
      when Array                             then JSON::Any.new(raw.map { |item| convert(item) })
      when Nil, Bool, Int64, Float64, String then JSON::Any.new(raw)
      when Time                              then JSON::Any.new(raw.to_rfc3339)
      else                                        fail("unsupported YAML value: #{raw.class}")
      end
    end

    private def fail(message : String) : NoReturn
      raise Failure.new(message)
    end
  end
end
