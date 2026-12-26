require "spec"
require "../yaml/runner"

private alias Args = Elasticsearch::YamlRunner::Args
private alias Handler = Proc(Nil, Args, JSON::Any)

# Runs inline YAML with fake handlers: `echo` returns its arguments, `log` records
# them, and `raise` fails with the typed error for `status`.
private def run(yaml : String, log = [] of String)
  dispatch = {
    "echo"  => Handler.new { |_, args| JSON::Any.new(args) },
    "log"   => Handler.new { |_, args| log << args["at"].as_s; JSON::Any.new(true) },
    "raise" => Handler.new do |_, args|
      status = args["status"].as_i
      error = {400 => Elasticsearch::BadRequestError, 404 => Elasticsearch::NotFoundError,
               409 => Elasticsearch::ConflictError}[status]
      raise error.new(status, JSON.parse(%({"error":{"type":"boom_exception"}})), "boom_exception")
    end,
  }
  file = File.tempfile("runner", ".yml", &.print(yaml))
  begin
    Elasticsearch::YamlRunner::Runner(Nil).new(nil, dispatch).run(file.path)
  ensure
    file.delete
  end
end

# The error of a one-test file whose steps follow an `echo` of a sample response.
private def error_of(*steps : String)
  response = %({ id: abc, n: 2, zero: 0, flag: false, empty: "", list: [ { a.b: x } ], text: "count 12" })
  yaml = String.build do |io|
    io << "\"t\":\n  - do: { echo: " << response << " }\n"
    steps.each { |step| io << "  - " << step << "\n" }
  end
  run(yaml).results.first.error
end

describe Elasticsearch::YamlRunner do
  it "passes and fails match" do
    error_of("match: { n: 2 }", "match: { list.0.a\\.b: x }", "match: { list: [ { a.b: x } ] }",
      "match: { text: '/ count \\s \\d+ /' }").should be_nil
    error_of("match: { '': { id: abc } }").not_nil!.should contain(%(match ""))
    error_of("match: { n: 3 }").not_nil!.should contain("expected 3, got 2")
    error_of("match: { list.1: x }").not_nil!.should contain("not found")
    error_of("match: { text: /^\\d+$/ }").should_not be_nil
  end

  it "passes and fails length, is_true and is_false" do
    error_of("length: { list: 1 }", "length: { id: 3 }", "length: { '': 7 }", "is_true: id",
      "is_false: zero", "is_false: flag", "is_false: empty", "is_false: nope").should be_nil
    error_of("length: { list: 2 }").should_not be_nil
    error_of("length: { n: 1 }").should_not be_nil
    error_of("is_true: nope").not_nil!.should contain("missing")
    error_of("is_true: zero").should_not be_nil
    error_of("is_false: id").should_not be_nil
  end

  it "treats the strings false and 0 as false" do
    strings = "do: { echo: { lower: 'false', mixed: 'False', zero: '0', other: 'true' } }"
    error_of(strings, "is_false: lower", "is_false: mixed", "is_false: zero", "is_true: other").should be_nil
    {"lower", "mixed", "zero"}.each do |key|
      error_of(strings, "is_true: #{key}").not_nil!.should contain("is_true #{key}")
    end
    error_of(strings, "is_false: other").not_nil!.should contain("is_false other")
  end

  it "looks up paths starting with a variable in the stashed value" do
    steps = {"set: { list.0: item, id: key }", "do: { echo: { nodes: { abc: { up: true } } } }"}
    error_of(*steps, "match: { $item.a\\.b: x }", "match: { '${item}.a\\.b': x }", "match: { $key: abc }",
      "is_true: $item.a\\.b", "is_false: $item.nope", "is_true: $body.nodes",
      "match: { $body.nodes.$key.up: true }", "is_true: nodes.$key.up").should be_nil
    error_of(*steps, "is_false: $item.a\\.b").not_nil!.should contain(%(value is "x"))
    error_of(*steps, "is_true: $item.nope").not_nil!.should contain("missing")
    error_of(*steps, "match: { $item.a\\.b: y }").not_nil!.should contain(%(expected "y", got "x"))
    error_of(*steps, "is_false: $body.nodes.$key.up").should_not be_nil
    error_of("is_false: $unset.x").not_nil!.should contain("$unset is not in the stash")
  end

  it "stashes values and substitutes them in arguments, paths and expected values" do
    error_of("set: { n: num, id: key }",
      "do: { echo: { n: $num, path: 'a/${key}', abc: 1 } }",
      "match: { n: 2 }", "match: { path: a/abc }", "match: { n: $num }", "match: { $body.$key: 1 }").should be_nil
    error_of("set: { nope: v }").should_not be_nil
    error_of("match: { n: $unset }").not_nil!.should contain("$unset is not in the stash")
  end

  it "maps catch to the typed errors" do
    {"missing" => 404, "conflict" => 409, "bad_request" => 400, "/boom_\\w+/" => 409}.each do |name, status|
      error_of("do: { catch: '#{name}', raise: { status: #{status} } }",
        "match: { error.type: boom_exception }").should be_nil
    end
    error_of("do: { catch: missing, raise: { status: 409 } }").not_nil!.should contain("ConflictError")
    error_of("do: { catch: /other/, raise: { status: 409 } }").should_not be_nil
    error_of("do: { catch: missing, echo: {} }").not_nil!.should contain("no error was raised")
    error_of("do: { catch: request, echo: {} }").not_nil!.should contain("unsupported catch")
    error_of("do: { raise: { status: 404 } }").should_not be_nil
  end

  it "names the file and test for unknown steps and APIs" do
    error = error_of("gte: { n: 1 }").not_nil!
    error.should match(/runner.*\.yml: "t": test: unknown step "gte"/)
    error_of("do: { catch: missing, nope.api: {} }").not_nil!.should contain(%("nope.api" is not in the dispatch table))
    error_of("do: { echo: {}, warnings: [ x ] }").not_nil!.should contain("exactly one API")
    run(%("t": [])).results.first.error.not_nil!.should contain("no steps")
    expect_raises(Elasticsearch::YamlRunner::Failure, "no tests found") { run("setup: []") }
  end

  it "names the file when it cannot be loaded" do
    expect_raises(Elasticsearch::YamlRunner::Failure, /runner.*\.yml: .*line/) { run("\"t\": [") }
  end

  it "rejects sections that are not a list of steps" do
    message = %(must be a list of steps, got "foo")
    report = run("setup: foo\nteardown: foo\n\"t\":\n  - do: { echo: {} }\n")
    error = report.results.first.error.not_nil!
    error.should contain("setup: #{message}")
    error.should contain("teardown: #{message}")
    run(%("t": foo)).results.first.error.not_nil!.should contain("test: #{message}")
  end

  it "skips files that do not apply to the stack" do
    {"stack: false" => "stack", "feature_flag: views" => "views"}.each do |requirement, reason|
      report = run("requires: { #{requirement} }\n---\n\"t\":\n  - nope: 1\n")
      report.skipped.not_nil!.should contain(reason)
      report.results.should be_empty
    end
  end

  it "runs setup and teardown around each test, also after a failure" do
    log = [] of String
    report = run(<<-YAML, log)
      ---
      requires: { stack: true }
      ---
      setup:
        - do: { log: { at: setup } }
      ---
      teardown:
        - do: { log: { at: teardown } }
      ---
      "fails":
        - do: { log: { at: first } }
        - is_false: ''
      ---
      "passes":
        - do: { log: { at: second } }
      YAML
    report.results.map { |r| {r.name, r.error.nil?} }.should eq([{"fails", false}, {"passes", true}])
    log.should eq(%w(setup first teardown setup second teardown))
  end

  it "runs teardown but not the test when setup fails" do
    log = [] of String
    report = run("setup:\n  - bad: 1\nteardown:\n  - do: { log: { at: teardown } }\n\"t\":\n  - do: { log: { at: test } }\n", log)
    report.results.first.error.not_nil!.should contain(%(setup: unknown step "bad"))
    log.should eq(["teardown"])
  end
end
