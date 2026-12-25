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

private def source_with(*pages : String) : ReindexClient
  client = ReindexClient.new
  pages.each { |page| client.replies << page }
  client.replies << hits_page([] of String) << "{}"
  client
end

private SOURCE_CALLS = ["GET src/_search", "POST _search/scroll", "DELETE _search/scroll"]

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
    source.recorder.requests[0].params["scroll"].should eq "5m"
    source.recorder.requests[0].params["size"].should eq "500"
    JSON.parse(source.recorder.requests[0].body.not_nil!)["query"].should eq JSON.parse(query.to_json)
    query.should eq({"term" => {"a" => "b"}})
    target.calls.should eq ["POST dst/_bulk"]
    target.lines(0).should eq [
      %({"index":{"_id":"1","routing":"r"}}), %({"n":"1"}),
      %({"index":{"_id":"2","routing":"r"}}), %({"n":"2"}),
    ].map { |line| JSON.parse(line) }
  end

  it "uses one client by default, with op_type create and without routing" do
    client = ReindexClient.new
    client.replies << hits_page(["1"], routing: "r") << hits_page([] of String) << "{}" << items(201)
    indices = ["src"]

    Elasticsearch::Helpers.reindex(client, indices, "dst", op_type: "create", preserve_routing: false,
      chunk_size: 20_000, scroll: "1m").success_count.should eq 1

    indices.should eq ["src"]
    client.calls.should eq SOURCE_CALLS + ["POST dst/_bulk"]
    client.recorder.requests[0].params["size"].should eq "10000"
    client.recorder.requests[0].params["scroll"].should eq "1m"
    client.lines(3)[0].should eq JSON.parse(%({"create":{"_id":"1"}}))
  end

  it "raises BulkIndexError on the first failed chunk and clears the scroll" do
    source = ReindexClient.new
    source.replies << hits_page(["1", "2"]) << "{}"
    target = ReindexClient.new
    target.replies << items(409)

    error = expect_raises(Elasticsearch::Helpers::BulkIndexError) do
      Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target, chunk_size: 1)
    end
    error.errors.size.should eq 1
    source.calls.should eq ["GET src/_search", "DELETE _search/scroll"]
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
    source = ReindexClient.new
    source.replies << hits_page(["1", "2"]) << "{}"
    target = ReindexClient.new
    target.replies << Elasticsearch::ConnectionError.new("target down")

    expect_raises(Elasticsearch::ConnectionError, "target down") do
      Elasticsearch::Helpers.reindex(source, "src", "dst", target_client: target, chunk_size: 1)
    end
    source.calls.should eq ["GET src/_search", "DELETE _search/scroll"]
  end

  it "raises for a hit without _source and clears the scroll" do
    client = ReindexClient.new
    client.replies << %({"_scroll_id":"s1","hits":{"hits":[{"_id":"1"}]}}) << "{}"

    expect_raises(ArgumentError, "without _source") do
      Elasticsearch::Helpers.reindex(client, "src", "dst")
    end
    client.calls.should eq ["GET src/_search", "DELETE _search/scroll"]
  end

  it "rejects invalid arguments without a request" do
    client = ReindexClient.new
    expect_raises(ArgumentError, "op_type") { Elasticsearch::Helpers.reindex(client, "src", "dst", op_type: "update") }
    expect_raises(ArgumentError, "chunk_size") { Elasticsearch::Helpers.reindex(client, "src", "dst", chunk_size: 0) }
    expect_raises(ArgumentError, "target_index") { Elasticsearch::Helpers.reindex(client, "src", " ") }
    expect_raises(ArgumentError, "at least one index") { Elasticsearch::Helpers.reindex(client, "", "dst") }
    client.calls.should be_empty
  end
end
