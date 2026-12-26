require "./support/fake_transport"

# Answers from a queue, so that each request gets its own response.
class ReindexClient < Elasticsearch::Test::FakeClient
  getter replies = [] of String | Exception

  def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil)
    recorder.record(method, path, params, body, headers, ndjson)
    answer = replies.shift
    raise answer if answer.is_a?(Exception)
    Elasticsearch::API::Common::Response.new(200, JSON.parse(answer), HTTP::Headers.new)
  end

  def calls
    recorder.requests.map { |r| "#{r.method} #{r.path}" }
  end

  # The NDJSON lines of request `i`.
  def lines(i)
    recorder.requests[i].body.not_nil!.lines.map { |line| JSON.parse(line) }
  end
end

private def hits_page(ids : Array(String), routing : String? = nil) : String
  hits = ids.map do |id|
    {"_index" => "src", "_id" => id, "_routing" => routing, "_source" => {"n" => id}}.to_h.compact
  end
  {"_scroll_id" => "s1", "hits" => {"hits" => hits}}.to_json
end

private def items(*statuses : Int32) : String
  {"items" => statuses.to_a.map { |s| {"index" => {"status" => s}} }}.to_json
end

private def info(number = "9.5.0", build_flavor = "default") : String
  {"version" => {"number" => number, "build_flavor" => build_flavor}}.to_json
end

# A client that has `info` queued as the answer to the version check.
private def source_client(answer : String | Exception = info) : ReindexClient
  client = ReindexClient.new
  client.replies << answer
  client
end

private def source_with(*pages : String) : ReindexClient
  client = source_client
  pages.each { |page| client.replies << page }
  client.replies << hits_page([] of String) << "{}"
  client
end

private def rejection(reason : String) : Elasticsearch::BadRequestError
  body = JSON.parse({"error" => {"type" => "parsing_exception", "reason" => reason}}.to_json)
  Elasticsearch::BadRequestError.new(400, body, "parsing_exception", reason)
end

private def search_body(client : ReindexClient, i = 1)
  JSON.parse(client.recorder.requests[i].body.not_nil!)
end

private SOURCE_CALLS = ["GET ", "GET src/_search", "POST _search/scroll", "DELETE _search/scroll"]

describe "Elasticsearch::Helpers.reindex" do
  it "reads from one client and writes to the other, keeping _id and routing" do
    source = source_with(hits_page(["1", "2"], routing: "r"))
    target = ReindexClient.new
    target.replies << items(201, 201)
    query = {"term" => {"a" => "b"}}

    result = Elasticsearch::Helpers.reindex(source, "src", "dst", query: query, target_client: target)

    result.success_count.should eq 2
    result.errors.should be_empty
    source.calls.should eq SOURCE_CALLS
    source.recorder.requests[1].params["scroll"].should eq "5m"
    source.recorder.requests[1].params["size"].should eq "500"
    search_body(source)["query"].should eq JSON.parse(query.to_json)
    query.should eq({"term" => {"a" => "b"}})
    target.calls.should eq ["POST dst/_bulk"]
    target.lines(0).should eq [
      %({"index":{"_id":"1","routing":"r"}}), %({"n":"1"}),
      %({"index":{"_id":"2","routing":"r"}}), %({"n":"2"}),
    ].map { |line| JSON.parse(line) }
  end

  it "uses one client by default, with op_type create and without routing" do
    client = source_client
    client.replies << hits_page(["1"], routing: "r") << hits_page([] of String) << "{}" << items(201)
    indices = ["src"]

    Elasticsearch::Helpers.reindex(client, indices, "dst", op_type: "create", preserve_routing: false,
      chunk_size: 20_000, scroll: "1m").success_count.should eq 1

    indices.should eq ["src"]
    client.calls.should eq SOURCE_CALLS + ["POST dst/_bulk"]
    client.recorder.requests[1].params["size"].should eq "10000"
    client.recorder.requests[1].params["scroll"].should eq "1m"
    client.lines(4)[0].should eq JSON.parse(%({"create":{"_id":"1"}}))
  end

  it "raises BulkIndexError on the first failed chunk and clears the scroll" do
    source = source_client
    source.replies << hits_page(["1", "2"]) << "{}"
    target = ReindexClient.new
    target.replies << items(409)

    error = expect_raises(Elasticsearch::Helpers::BulkIndexError) do
      Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target, chunk_size: 1)
    end
    error.errors.size.should eq 1
    source.calls.should eq ["GET ", "GET src/_search", "DELETE _search/scroll"]
    target.calls.size.should eq 1
  end

  it "collects item errors across chunks when raise_on_error is false" do
    source = source_with(hits_page(["1", "2", "3"]))
    target = ReindexClient.new
    target.replies << items(201) << items(409) << items(201)

    result = Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target,
      chunk_size: 1, raise_on_error: false)

    result.success_count.should eq 2
    result.errors.size.should eq 1
    source.calls.should eq SOURCE_CALLS
  end

  it "clears the scroll when the bulk request fails" do
    source = source_client
    source.replies << hits_page(["1", "2"]) << "{}"
    target = ReindexClient.new
    target.replies << Elasticsearch::ConnectionError.new("target down")

    expect_raises(Elasticsearch::ConnectionError, "target down") do
      Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target, chunk_size: 1)
    end
    source.calls.should eq ["GET ", "GET src/_search", "DELETE _search/scroll"]
  end

  it "raises for a hit without _source and clears the scroll" do
    client = source_client
    client.replies << %({"_scroll_id":"s1","hits":{"hits":[{"_id":"1"}]}}) << "{}"

    expect_raises(ArgumentError, "without _source") do
      Elasticsearch::Helpers.reindex(client, "src", "dst")
    end
    client.calls.should eq ["GET ", "GET src/_search", "DELETE _search/scroll"]
  end

  it "rejects invalid arguments without a request" do
    client = ReindexClient.new
    expect_raises(ArgumentError, "op_type") { Elasticsearch::Helpers.reindex(client, "src", "dst", op_type: "update") }
    expect_raises(ArgumentError, "chunk_size") { Elasticsearch::Helpers.reindex(client, "src", "dst", chunk_size: 0) }
    expect_raises(ArgumentError, "target_index") { Elasticsearch::Helpers.reindex(client, "src", " ") }
    expect_raises(ArgumentError, "at least one index") { Elasticsearch::Helpers.reindex(client, "", "dst") }
    client.calls.should be_empty
  end

  [{"9.1.0", "default"}, {"9.6.0-SNAPSHOT", "default"}, {"10.0.0", "default"}, {"8.11.0", "serverless"}].each do |(number, flavor)|
    it "asks for vectors and drops _inference_fields on #{number} (#{flavor})" do
      client = source_client(info(number, flavor))
      client.replies << %({"hits":{"hits":[{"_id":"1","_source":{"v":[1.5],"_inference_fields":{}}}]}}) << items(201)

      Elasticsearch::Helpers.reindex(client, "src", "dst")

      search_body(client)["_source"].should eq JSON.parse(%({"exclude_vectors":false}))
      client.lines(2)[1].should eq JSON.parse(%({"v":[1.5]}))
    end
  end

  ["7.17.0", "8.19.0", "9.0.4"].each do |number|
    it "sends no _source option to #{number}" do
      client = source_client(info(number))
      client.replies << hits_page([] of String) << "{}"

      Elasticsearch::Helpers.reindex(client, "src", "dst")

      search_body(client)["_source"]?.should be_nil
    end
  end

  it "checks the version of the source cluster, not of the target" do
    source = source_client(info("9.0.0"))
    source.replies << hits_page(["1"]) << hits_page([] of String) << "{}"
    target = ReindexClient.new
    target.replies << items(201)

    Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target)

    search_body(source)["_source"]?.should be_nil
    target.calls.should eq ["POST dst/_bulk"]
  end

  forbidden = Elasticsearch::AuthorizationError.new(403)
  {"info is forbidden" => forbidden, "info has no version" => "{}"}.each do |name, answer|
    it "asks for vectors when #{name}" do
      client = source_client(answer)
      client.replies << hits_page([] of String) << "{}"

      Elasticsearch::Helpers.reindex(client, "src", "dst")

      search_body(client)["_source"].should eq JSON.parse(%({"exclude_vectors":false}))
    end
  end

  it "repeats the search without the option when an unknown version rejects it" do
    client = source_client(forbidden)
    client.replies << rejection("Unknown key for a VALUE_BOOLEAN in [exclude_vectors].")
    client.replies << hits_page(["1"]) << hits_page([] of String) << "{}" << items(201)

    Elasticsearch::Helpers.reindex(client, "src", "dst").success_count.should eq 1

    search_body(client, 1)["_source"]?.should_not be_nil
    search_body(client, 2)["_source"]?.should be_nil
  end

  it "does not repeat the search after another bad request" do
    client = source_client(forbidden)
    client.replies << rejection("failed to create query")

    expect_raises(Elasticsearch::BadRequestError, "failed to create query") do
      Elasticsearch::Helpers.reindex(client, "src", "dst")
    end
    client.calls.should eq ["GET ", "GET src/_search"]
  end
end
