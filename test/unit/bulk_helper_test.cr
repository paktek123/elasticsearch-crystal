require "../spec_helper_base"
require "base64"

# Stubs the helper's network boundary (send_bulk) and records NDJSON bodies.
class FakeBulkIndexer < Elasticsearch::Helpers::BulkIndexer
  property bodies = [] of String
  property sleeps = [] of Time::Span
  # Each entry is the status for the item at that position within a call;
  # `responses` is consumed one array per send_bulk call (default: all 200).
  property responses = [] of Array(Int32)
  # When set, send_bulk returns this {status, body} instead of per-item results.
  property raw_response : {Int32, String}? = nil

  protected def send_bulk(body : String) : {Int32, String}
    @bodies << body
    if raw = @raw_response
      return raw
    end
    n = body.lines.count { |l| l.starts_with?(%({"index")) || l.starts_with?(%({"create")) || l.starts_with?(%({"update")) || l.starts_with?(%({"delete")) }
    statuses = @responses.empty? ? Array.new(n, 200) : @responses.shift
    items = statuses.map do |s|
      s < 300 ? %({"index":{"status":#{s}}}) : %({"index":{"status":#{s},"error":"boom"}})
    end
    {200, %({"errors":false,"items":[#{items.join(",")}]})}
  end

  protected def sleep_for(span : Time::Span) : Nil
    @sleeps << span
  end
end

class BodyTextIndexer < Elasticsearch::Helpers::BulkIndexer
  def text(body : JSON::Any | String) : String
    body_text(body)
  end
end

def bulk_client
  Elasticsearch::API::Client.new({:host => "localhost", :port => 9250})
end

def index_actions(n : Int32)
  Array.new(n) { |i| Elasticsearch::Helpers::BulkAction.new("index", "t", i.to_s, {"n" => i}) }
end

describe Elasticsearch::Helpers::BulkIndexer do
  it "chunks by action count" do
    indexer = FakeBulkIndexer.new(bulk_client, chunk_size: 500)
    result = indexer.run(index_actions(1200))
    indexer.bodies.size.should eq 3
    indexer.bodies.map { |b| b.lines.size // 2 }.should eq [500, 500, 200]
    result.success_count.should eq 1200
    result.errors.should be_empty
  end

  it "chunks by bytes" do
    action = index_actions(1)[0]
    line_bytes = FakeBulkIndexer.new(bulk_client).serialize(action).bytesize
    indexer = FakeBulkIndexer.new(bulk_client, max_chunk_bytes: line_bytes * 2 + 1)
    indexer.run(index_actions(5))
    indexer.bodies.map { |b| b.lines.size // 2 }.should eq [2, 2, 1]
  end

  it "builds NDJSON with a trailing newline and no source for delete" do
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.run([
      Elasticsearch::Helpers::BulkAction.new("index", "t", "1", {"a" => 1}),
      Elasticsearch::Helpers::BulkAction.new("delete", "t", "2"),
    ])
    indexer.bodies[0].should eq %({"index":{"_index":"t","_id":"1"}}\n{"a":1}\n{"delete":{"_index":"t","_id":"2"}}\n)
  end

  it "raises on item errors by default" do
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.responses = [[200, 400]]
    expect_raises(Elasticsearch::Helpers::BulkIndexError) { indexer.run(index_actions(2)) }
  end

  it "returns errors when raise_on_error is false" do
    indexer = FakeBulkIndexer.new(bulk_client, raise_on_error: false)
    indexer.responses = [[200, 400]]
    result = indexer.run(index_actions(2))
    result.success_count.should eq 1
    result.errors.size.should eq 1
  end

  it "retries 429 items with exponential backoff" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 3, initial_backoff: 1.second)
    indexer.responses = [[200, 429, 429], [429, 200], [200]]
    result = indexer.run(index_actions(3))
    result.success_count.should eq 3
    indexer.sleeps.should eq [1.second, 2.seconds]
    indexer.bodies.map { |b| b.lines.size // 2 }.should eq [3, 2, 1]
  end

  it "reports 429 items as errors once retries are exhausted" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 1, raise_on_error: false)
    indexer.responses = [[429], [429]]
    result = indexer.run(index_actions(1))
    result.success_count.should eq 0
    result.errors.size.should eq 1
  end

  it "flushes a partial chunk from a channel after flush_interval" do
    indexer = FakeBulkIndexer.new(bulk_client, flush_interval: 20.milliseconds)
    channel = Channel(Elasticsearch::Helpers::BulkAction).new
    done = Channel(Elasticsearch::Helpers::BulkResult).new
    spawn { done.send(indexer.consume(channel)) }
    index_actions(2).each { |a| channel.send(a) }
    sleep 100.milliseconds
    indexer.bodies.size.should eq 1
    channel.close
    done.receive.success_count.should eq 2
  end

  it "rejects sources that do not fit the op" do
    action = Elasticsearch::Helpers::BulkAction
    expect_raises(ArgumentError) { action.new("delete", "t", "1", {"x" => 1}) }
    expect_raises(ArgumentError) { action.new("index", "t", "1") }
    expect_raises(ArgumentError) { action.new("create", "t", "1") }
    expect_raises(ArgumentError) { action.new("update", "t", "1") }
  end

  it "serializes create and update actions" do
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.serialize(Elasticsearch::Helpers::BulkAction.new("create", "t", "1", {"a" => 1}))
      .should eq %({"create":{"_index":"t","_id":"1"}}\n{"a":1}\n)
    indexer.serialize(Elasticsearch::Helpers::BulkAction.new("update", "t", "1", {"doc" => {"a" => 2}}))
      .should eq %({"update":{"_index":"t","_id":"1"}}\n{"doc":{"a":2}}\n)
  end

  it "flushes on a fixed schedule even when actions keep arriving" do
    indexer = FakeBulkIndexer.new(bulk_client, flush_interval: 50.milliseconds)
    channel = Channel(Elasticsearch::Helpers::BulkAction).new
    done = Channel(Elasticsearch::Helpers::BulkResult).new
    spawn { done.send(indexer.consume(channel)) }
    10.times do |i|
      channel.send(Elasticsearch::Helpers::BulkAction.new("index", "t", i.to_s, {"n" => i}))
      sleep 20.milliseconds
    end
    indexer.bodies.size.should be >= 1
    channel.close
    done.receive.success_count.should eq 10
  end

  it "consumes a channel without flush_interval" do
    indexer = FakeBulkIndexer.new(bulk_client)
    channel = Channel(Elasticsearch::Helpers::BulkAction).new
    done = Channel(Elasticsearch::Helpers::BulkResult).new
    spawn { done.send(indexer.consume(channel)) }
    index_actions(3).each { |a| channel.send(a) }
    channel.close
    done.receive.success_count.should eq 3
    indexer.bodies.size.should eq 1
  end

  it "caps backoff at max_backoff for large max_retries" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 40, raise_on_error: false, max_backoff: 10.seconds)
    indexer.responses = Array.new(41) { [429] }
    result = indexer.run(index_actions(1))
    result.errors.size.should eq 1
    indexer.sleeps.size.should eq 40
    indexer.sleeps.max.should eq 10.seconds
  end

  it "retries a whole-request 429" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 1, raise_on_error: false)
    indexer.raw_response = {429, "{}"}
    result = indexer.run(index_actions(2))
    result.success_count.should eq 0
    result.errors.size.should eq 2
    indexer.bodies.size.should eq 2
    indexer.sleeps.size.should eq 1
  end

  it "raises BulkRequestError with a truncated message on other failures" do
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.raw_response = {500, "x" * 5000}
    error = expect_raises(Elasticsearch::Helpers::BulkRequestError) { indexer.run(index_actions(1)) }
    error.status.should eq 500
    error.body.size.should eq 5000
    error.message.not_nil!.size.should be < 1200
  end

  it "sends through the client transport with the index, refresh and pipeline" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.respond_with(200, %({"errors":false,"items":[{"index":{"status":200}}]}))
    indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "my idx", refresh: "true", pipeline: "p1")
    indexer.run(index_actions(1)).success_count.should eq 1
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "my%20idx/_bulk"
    r.params.should eq({"refresh" => "true", "pipeline" => "p1"})
    r.body.should eq %({"index":{"_index":"t","_id":"0"}}\n{"n":0}\n)
    client.recorder.requests.clear
    Elasticsearch::Helpers::BulkIndexer.new(client).run(index_actions(1))
    client.recorder.last.path.should eq "_bulk"
  end

  it "uses the client's own base URL, so api_key and cloud_id clients work" do
    # Both clients build their endpoint from the client config; the helper never reads host/scheme itself.
    key = Elasticsearch::API::Client.new({:host => "es.local", :port => 9243, :api_key => "k"})
    cloud = Elasticsearch::API::Client.new({:cloud_id => "demo:#{Base64.strict_encode("example.es.io$abc123")}"})
    [key, cloud].each do |c|
      indexer = FakeBulkIndexer.new(c)
      indexer.run(index_actions(1)).success_count.should eq 1
    end
  end

  it "reads a parsed JSON response body from the transport" do
    client = Elasticsearch::Test::FakeClient.new
    body = JSON.parse(%({"errors":false,"items":[{"index":{"status":200}},{"index":{"status":200}}]}))
    client.recorder.respond_with(200, body.to_json)
    # a real transport returns a parsed JSON::Any, which must be re-serialized, not to_s'd
    indexer = Elasticsearch::Helpers::BulkIndexer.new(client)
    indexer.run(index_actions(2)).success_count.should eq 2
    BodyTextIndexer.new(client).text(body).should eq body.to_json
    BodyTextIndexer.new(client).text("raw").should eq "raw"
  end

  it "returns error statuses instead of raising so 429 can be retried" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.respond_with(400, %({"error":"bad"}))
    expect_raises(Elasticsearch::Helpers::BulkRequestError) do
      Elasticsearch::Helpers::BulkIndexer.new(client).run(index_actions(1))
    end
  end

  it "writes each metadata option to the action line" do
    action = Elasticsearch::Helpers::BulkAction
    indexer = FakeBulkIndexer.new(bulk_client)
    {
      action.new("index", id: "1", source: {"a" => 1}, if_seq_no: 0, if_primary_term: 2_i64) => %("if_seq_no":0,"if_primary_term":2),
      action.new("index", id: "1", source: {"a" => 1}, version: 5_000_000_000) => %("version":5000000000),
      action.new("index", id: "1", source: {"a" => 1}, version_type: "external") => %("version_type":"external"),
      action.new("index", id: "1", source: {"a" => 1}, pipeline: "p1") => %("pipeline":"p1"),
      action.new("index", id: "1", source: {"a" => 1}, require_alias: false) => %("require_alias":false),
      action.new("index", id: "1", source: {"a" => 1}, require_data_stream: true) => %("require_data_stream":true),
      action.new("update", id: "1", source: {"a" => 1}, retry_on_conflict: 3) => %("retry_on_conflict":3),
      action.new("index", id: "1", source: {"a" => 1}, dynamic_templates: {"f" => "t"}) => %("dynamic_templates":{"f":"t"}),
    }.each do |item, field|
      indexer.serialize(item).should eq %({"#{item.op}":{"_id":"1",#{field}}}\n{"a":1}\n)
    end
  end

  it "writes the options each op supports" do
    action = Elasticsearch::Helpers::BulkAction
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.serialize(action.new("delete", id: "1", if_seq_no: 3, if_primary_term: 1, version: 2, version_type: "external"))
      .should eq %({"delete":{"_id":"1","if_seq_no":3,"if_primary_term":1,"version":2,"version_type":"external"}}\n)
    indexer.serialize(action.new("update", "t", "1", {"doc" => {"a" => 1}}, "r",
      if_seq_no: 3, if_primary_term: 1, pipeline: "p", require_alias: true))
      .should eq %({"update":{"_index":"t","_id":"1","routing":"r","if_seq_no":3,"if_primary_term":1,"pipeline":"p","require_alias":true}}\n{"doc":{"a":1}}\n)
    indexer.serialize(action.new("create", id: "1", source: {"a" => 1}, pipeline: "p", require_alias: true,
      require_data_stream: false, dynamic_templates: {"f" => "t"}))
      .should eq %({"create":{"_id":"1","pipeline":"p","require_alias":true,"require_data_stream":false,"dynamic_templates":{"f":"t"}}}\n{"a":1}\n)
  end

  it "rejects options the op does not support" do
    action = Elasticsearch::Helpers::BulkAction
    doc = {"a" => 1}
    templates = {"f" => "t"}
    {
      "create does not support if_seq_no"           => -> { action.new("create", source: doc, if_seq_no: 1, if_primary_term: 1) },
      "create does not support if_primary_term"     => -> { action.new("create", source: doc, if_primary_term: 1) },
      "create does not support version"             => -> { action.new("create", source: doc, version: 1) },
      "create does not support version_type"        => -> { action.new("create", source: doc, version_type: "external") },
      "update does not support version"             => -> { action.new("update", source: doc, version: 1) },
      "update does not support version_type"        => -> { action.new("update", source: doc, version_type: "external") },
      "index does not support retry_on_conflict"    => -> { action.new("index", source: doc, retry_on_conflict: 1) },
      "create does not support retry_on_conflict"   => -> { action.new("create", source: doc, retry_on_conflict: 1) },
      "delete does not support retry_on_conflict"   => -> { action.new("delete", retry_on_conflict: 0) },
      "delete does not support pipeline"            => -> { action.new("delete", pipeline: "p") },
      "delete does not support require_alias"       => -> { action.new("delete", require_alias: false) },
      "delete does not support require_data_stream" => -> { action.new("delete", require_data_stream: true) },
      "update does not support require_data_stream" => -> { action.new("update", source: doc, require_data_stream: false) },
      "delete does not support dynamic_templates"   => -> { action.new("delete", dynamic_templates: templates) },
      "update does not support dynamic_templates"   => -> { action.new("update", source: doc, dynamic_templates: templates) },
    }.each do |message, build|
      expect_raises(ArgumentError, "Bulk #{message}") { build.call }
    end
  end

  it "requires if_seq_no and if_primary_term together" do
    action = Elasticsearch::Helpers::BulkAction
    message = "Bulk if_seq_no and if_primary_term must be given together"
    expect_raises(ArgumentError, message) { action.new("index", source: {"a" => 1}, if_seq_no: 0) }
    expect_raises(ArgumentError, message) { action.new("delete", if_primary_term: 1) }
  end

  it "keeps the metadata when retrying a 429 item" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 1)
    indexer.responses = [[200, 429], [200]]
    indexer.run([
      Elasticsearch::Helpers::BulkAction.new("index", "t", "1", {"a" => 1}),
      Elasticsearch::Helpers::BulkAction.new("index", "t", "2", {"a" => 2}, if_seq_no: 7, if_primary_term: 1, pipeline: "p"),
    ]).success_count.should eq 2
    indexer.bodies[1].should eq %({"index":{"_index":"t","_id":"2","if_seq_no":7,"if_primary_term":1,"pipeline":"p"}}\n{"a":2}\n)
  end

  it "sends the request parameters that are set" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.respond_with(200, %({"errors":false,"items":[{"index":{"status":200}}]}))
    Elasticsearch::Helpers::BulkIndexer.new(client, routing: "r1", timeout: "2m",
      wait_for_active_shards: "all", require_alias: true, require_data_stream: false).run(index_actions(1))
    client.recorder.last.params.should eq({"routing" => "r1", "timeout" => "2m",
                                           "wait_for_active_shards" => "all", "require_alias" => "true", "require_data_stream" => "false"})
    Elasticsearch::Helpers::BulkIndexer.new(client, wait_for_active_shards: 2).run(index_actions(1))
    client.recorder.last.params.should eq({"wait_for_active_shards" => "2"})
    Elasticsearch::Helpers::BulkIndexer.new(client).run(index_actions(1))
    client.recorder.last.params.should be_empty
  end

  it "retries items with a status in retry_on_status" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 1, retry_on_status: [503])
    indexer.responses = [[200, 503], [200]]
    indexer.run(index_actions(2)).success_count.should eq 2
    indexer.bodies.map { |b| b.lines.size // 2 }.should eq [2, 1]

    # 429 is not retried once it is left out of the list
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 1, retry_on_status: [503], raise_on_error: false)
    indexer.responses = [[429]]
    indexer.run(index_actions(1)).errors.size.should eq 1
    indexer.bodies.size.should eq 1
  end

  it "retries a whole request with a status in retry_on_status" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.queued << Elasticsearch::API::Common::Response.new(503, "{}", HTTP::Headers.new)
    client.recorder.respond_with(200, %({"errors":false,"items":[{"index":{"status":200}}]}))
    indexer = Elasticsearch::Helpers::BulkIndexer.new(client, max_retries: 1,
      initial_backoff: 1.millisecond, retry_on_status: [429, 503])
    indexer.run(index_actions(1)).success_count.should eq 1
    client.recorder.requests.size.should eq 2
    client.recorder.requests[0].body.should eq client.recorder.requests[1].body
  end

  it "raises BulkRequestError once the retries of a whole request run out" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 2, retry_on_status: [503], raise_on_error: false)
    indexer.raw_response = {503, "unavailable"}
    error = expect_raises(Elasticsearch::Helpers::BulkRequestError) { indexer.run(index_actions(1)) }
    error.status.should eq 503
    indexer.bodies.size.should eq 3
    indexer.sleeps.size.should eq 2
  end

  it "reports a whole-request 429 as item errors when it is not retried" do
    indexer = FakeBulkIndexer.new(bulk_client, max_retries: 2, retry_on_status: [503], raise_on_error: false)
    indexer.raw_response = {429, "{}"}
    result = indexer.run(index_actions(2))
    result.errors.map { |e| e["index"]["status"].as_i }.should eq [429, 429]
    indexer.bodies.size.should eq 1
  end

  it "refreshes once after the last chunk with run and consume" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.respond_with(200, %({"errors":false,"items":[{"index":{"status":200}}]}))
    indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "i", chunk_size: 1, refresh_on_completion: true)
    indexer.run(index_actions(2))
    client.recorder.requests.map(&.path).should eq ["i/_bulk", "i/_bulk", "i/_refresh"]

    client.recorder.requests.clear
    channel = Channel(Elasticsearch::Helpers::BulkAction).new(2)
    index_actions(2).each { |a| channel.send(a) }
    channel.close
    Elasticsearch::Helpers::BulkIndexer.new(client, chunk_size: 1, refresh_on_completion: "other").consume(channel)
    client.recorder.requests.map(&.path).should eq ["_bulk", "_bulk", "other/_refresh"]
  end

  it "does not refresh when run or consume raises" do
    client = Elasticsearch::Test::FakeClient.new
    client.recorder.respond_with(200, %({"errors":true,"items":[{"index":{"status":400}}]}))
    indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "i", refresh_on_completion: true)
    expect_raises(Elasticsearch::Helpers::BulkIndexError) { indexer.run(index_actions(1)) }
    channel = Channel(Elasticsearch::Helpers::BulkAction).new(1)
    channel.send(index_actions(1)[0])
    channel.close
    expect_raises(Elasticsearch::Helpers::BulkIndexError) { indexer.consume(channel) }
    client.recorder.requests.map(&.path).should eq ["i/_bulk", "i/_bulk"]
  end

  it "rejects refresh_on_completion without an index to refresh" do
    expect_raises(ArgumentError) { FakeBulkIndexer.new(bulk_client, refresh_on_completion: true) }
    expect_raises(ArgumentError) { FakeBulkIndexer.new(bulk_client, index: "i", refresh_on_completion: " ") }
  end

  it "accepts an Iterator of actions" do
    indexer = FakeBulkIndexer.new(bulk_client)
    indexer.run(index_actions(3).each).success_count.should eq 3
  end
end
