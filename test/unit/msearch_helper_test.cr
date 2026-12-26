require "../spec_helper_base"

# Answers `_msearch` offline: each item echoes the `n` of its search body.
# `statuses[n]` is a queue of error statuses to give that search before succeeding.
private class MSearchStub < Elasticsearch::API::Client
  getter paths = [] of String
  getter bodies = [] of String
  property statuses = {} of Int64 => Array(Int32)
  # Error statuses for whole requests, one consumed per call.
  property request_statuses = [] of Int32
  property gate : Channel(Nil)? = nil
  # Any request holding one of these searches is rejected as a whole with this status.
  property poison = {} of Int64 => Int32
  # A body to answer the next request with, in place of the echo.
  property next_body : (JSON::Any | String)? = nil

  def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil)
    @paths << path.to_s
    @bodies << body.to_s
    @gate.try(&.receive?)
    if code = @request_statuses.shift?
      raise Elasticsearch::ApiError.new(code, "", "rejected")
    end
    body.to_s.lines.each_slice(2) do |pair|
      n = JSON.parse(pair[1])["n"].as_i64
      if code = @poison[n]?
        raise Elasticsearch::ApiError.new(code, "", "rejected", "search #{n}")
      end
    end
    if other = @next_body
      @next_body = nil
      return Elasticsearch::API::Common::Response.new(200, other, HTTP::Headers.new)
    end
    items = body.to_s.lines.each_slice(2).map do |pair|
      n = JSON.parse(pair[1])["n"].as_i64
      if status = @statuses[n]?.try(&.shift?)
        %({"status":#{status},"error":{"type":"boom","reason":"bad #{n}"}})
      else
        %({"status":200,"n":#{n}})
      end
    end.to_a
    Elasticsearch::API::Common::Response.new(200, JSON.parse(%({"responses":[#{items.join(",")}]})), HTTP::Headers.new)
  end
end

private class TestMSearch < Elasticsearch::Helpers::MSearch
  getter sleeps = [] of Time::Span

  def queued : Int32
    @mutex.synchronize { @queue.size }
  end

  protected def sleep_for(span : Time::Span) : Nil
    @sleeps << span
  end
end

private def stub
  MSearchStub.new({:host => "localhost", :port => 9250})
end

private alias Outcome = {Int32, JSON::Any | Exception}

private def start(msearch, range, results = Channel(Outcome).new(100))
  range.each do |n|
    spawn do
      results.send({n, msearch.search({} of String => String, {"n" => n}).as(JSON::Any | Exception)})
    rescue ex
      results.send({n, ex.as(JSON::Any | Exception)})
    end
  end
  results
end

# Fails instead of hanging when a caller is never answered.
private def collect(results, count) : Hash(Int32, JSON::Any | Exception)
  answers = {} of Int32 => JSON::Any | Exception
  count.times do
    select
    when outcome = results.receive
      answers[outcome[0]] = outcome[1]
    when timeout(5.seconds)
      raise "a search was never answered"
    end
  end
  answers
end

private def wait_until(&)
  500.times do
    return if yield
    sleep 10.milliseconds
  end
  raise "condition never met"
end

private def n_of(answer)
  answer.as(JSON::Any)["n"].as_i
end

describe Elasticsearch::Helpers::MSearch do
  it "sends one NDJSON request once `operations` searches are waiting" do
    client = stub
    msearch = TestMSearch.new(client, index: "idx", operations: 3, flush_interval: 1.hour)
    answers = collect(start(msearch, 1..3), 3)
    (1..3).each { |n| n_of(answers[n]).should eq n }
    client.paths.should eq ["idx/_msearch"]
    client.bodies[0].lines.size.should eq 6
    client.bodies[0].should end_with "\n"
    msearch.close
  end

  it "flushes a partial batch after flush_interval" do
    client = stub
    msearch = TestMSearch.new(client, flush_interval: 20.milliseconds)
    n_of(collect(start(msearch, 1..1), 1)[1]).should eq 1
    client.paths.should eq ["_msearch"]
    msearch.close
  end

  it "sends what is waiting on close, then rejects new searches" do
    client = stub
    msearch = TestMSearch.new(client, operations: 100, flush_interval: 1.hour)
    results = start(msearch, 1..3)
    wait_until { msearch.queued == 3 }
    msearch.close
    msearch.close
    collect(results, 3).values.map { |a| n_of(a) }.sort.should eq [1, 2, 3]
    client.bodies.size.should eq 1
    expect_raises(Elasticsearch::Helpers::MSearchClosedError) { msearch.search("{}", %({"n":4})) }
  end

  it "answers searches queued behind an in-flight request on close" do
    client = stub
    gate = client.gate = Channel(Nil).new
    msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour)
    results = start(msearch, 1..2)
    wait_until { client.bodies.size == 1 }
    start(msearch, 3..5, results)
    wait_until { msearch.queued == 3 }
    closed = Channel(Nil).new
    spawn do
      msearch.close
      closed.send(nil)
    end
    gate.close
    collect(results, 5).keys.sort.should eq [1, 2, 3, 4, 5]
    closed.receive
    client.bodies.map(&.lines.size).should eq [4, 4, 2]
  end

  it "gives a failed item its own error and keeps working" do
    client = stub
    client.statuses[2_i64] = [404]
    msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour)
    answers = collect(start(msearch, 1..2), 2)
    n_of(answers[1]).should eq 1
    error = answers[2].as(Elasticsearch::Helpers::MSearchItemError)
    {error.status, error.error_type, error.reason}.should eq({404, "boom", "bad 2"})
    collect(start(msearch, 3..4), 2).values.map { |a| n_of(a) }.sort.should eq [3, 4]
    msearch.close
  end

  it "gives every caller the error of a failed request and keeps working" do
    client = stub
    client.request_statuses = [500]
    msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour, max_retries: 3)
    collect(start(msearch, 1..2), 2).values.each { |a| a.as(Elasticsearch::ApiError).status.should eq 500 }
    client.bodies.size.should eq 1
    n_of(collect(start(msearch, 3..4), 2)[3]).should eq 3
    msearch.close
  end

  {400, 413}.each do |status|
    it "resends each search on its own when a batch is rejected with #{status}" do
      client = stub
      client.poison[2_i64] = status
      msearch = TestMSearch.new(client, operations: 3, flush_interval: 1.hour)
      answers = collect(start(msearch, 1..3), 3)
      n_of(answers[1]).should eq 1
      n_of(answers[3]).should eq 3
      error = answers[2].as(Elasticsearch::ApiError)
      {error.status, error.reason}.should eq({status, "search 2"})
      client.bodies.map(&.lines.size).should eq [6, 2, 2, 2]
      msearch.close
    end
  end

  {401, 403}.each do |status|
    it "does not resend a batch rejected with #{status}" do
      client = stub
      client.request_statuses = [status]
      msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour, max_retries: 3)
      collect(start(msearch, 1..2), 2).values.each { |a| a.as(Elasticsearch::ApiError).status.should eq status }
      client.bodies.size.should eq 1
      msearch.close
    end
  end

  it "retries resent searches rejected with 429" do
    client = stub
    # the batch is rejected, then the first resent search is throttled
    client.request_statuses = [400, 429]
    msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour, max_retries: 1)
    answers = collect(start(msearch, 1..2), 2)
    n_of(answers[1]).should eq 1
    n_of(answers[2]).should eq 2
    client.bodies.map(&.lines.size).should eq [4, 2, 2, 2]
    msearch.sleeps.size.should eq 1
    msearch.close
  end

  it "answers every caller of a resent batch on close" do
    client = stub
    client.poison[1_i64] = 400
    msearch = TestMSearch.new(client, operations: 100, flush_interval: 1.hour)
    results = start(msearch, 1..2)
    wait_until { msearch.queued == 2 }
    msearch.close
    answers = collect(results, 2)
    answers[1].as(Elasticsearch::ApiError).status.should eq 400
    n_of(answers[2]).should eq 2
  end

  it "raises an Elasticsearch::Error for a response that is not JSON" do
    client = stub
    client.next_body = "<html>proxy</html>"
    msearch = TestMSearch.new(client, operations: 1)
    collect(start(msearch, 1..1), 1)[1].should be_a Elasticsearch::Error
    n_of(collect(start(msearch, 2..2), 1)[2]).should eq 2
    msearch.close
  end

  it "retries only the items rejected with 429, with backoff" do
    client = stub
    client.statuses[2_i64] = [429, 429]
    msearch = TestMSearch.new(client, operations: 2, flush_interval: 1.hour, max_retries: 2, initial_backoff: 1.second)
    answers = collect(start(msearch, 1..2), 2)
    n_of(answers[2]).should eq 2
    client.bodies.map(&.lines.size).should eq [4, 2, 2]
    msearch.sleeps.should eq [1.second, 2.seconds]
    msearch.close
  end

  it "retries a request rejected with 429 and gives up after max_retries" do
    client = stub
    client.request_statuses = [429, 429, 429]
    msearch = TestMSearch.new(client, operations: 1, max_retries: 1)
    collect(start(msearch, 1..1), 1)[1].as(Elasticsearch::ApiError).status.should eq 429
    client.bodies.size.should eq 2
    n_of(collect(start(msearch, 2..2), 1)[2]).should eq 2
    client.bodies.size.should eq 4
    msearch.close
  end

  it "raises on input that is not a JSON object without queueing it" do
    msearch = TestMSearch.new(stub)
    expect_raises(JSON::ParseException) { msearch.search("{}", "{") }
    expect_raises(ArgumentError) { msearch.search("{}", [1]) }
    msearch.queued.should eq 0
    msearch.close
  end

  it "rejects non-positive settings" do
    expect_raises(ArgumentError) { TestMSearch.new(stub, operations: 0) }
    expect_raises(ArgumentError) { TestMSearch.new(stub, flush_interval: Time::Span.zero) }
  end
end
