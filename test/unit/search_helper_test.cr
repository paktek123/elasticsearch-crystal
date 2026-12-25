require "./support/fake_transport"

# Answers from a queue, so that each request of a paging loop gets its own response.
class ScriptedSearchClient < Elasticsearch::Test::FakeClient
  getter replies = [] of Elasticsearch::API::Common::Response | Exception

  def reply(body : String)
    replies << Elasticsearch::API::Common::Response.new(200, JSON.parse(body), HTTP::Headers.new)
  end

  def perform_request(method, path, params = {} of String => String, body = {} of String => String | Nil, headers : Hash(String, String)? = nil, opaque_id : String? = nil, *, ndjson : Bool = false, endpoint : String? = nil)
    recorder.record(method, path, params, body, headers, ndjson)
    answer = replies.shift
    raise answer if answer.is_a?(Exception)
    answer
  end

  def calls
    recorder.requests.map { |r| "#{r.method} #{r.path}" }
  end

  def sent(i)
    JSON.parse(recorder.requests[i].body.not_nil!)
  end
end

private def page(ids : Array(Int32), pit : String? = nil, scroll : String? = nil) : String
  hits = ids.map { |i| {"_id" => i.to_s, "sort" => [i]} }
  {"pit_id" => pit, "_scroll_id" => scroll, "hits" => {"hits" => hits}}.to_h.compact.to_json
end

private def two_pages
  client = ScriptedSearchClient.new
  client.reply(%({"id":"pit-1"}))
  client.reply(page([1, 2], pit: "pit-2"))
  client.reply(page([3], pit: "pit-3"))
  client.reply(page([] of Int32, pit: "pit-4"))
  client.reply("{}")
  client
end

private PIT_CALLS = ["POST my_index/_pit", "GET _search", "GET _search", "GET _search", "DELETE _pit"]

describe "Elasticsearch::Helpers.each_hit" do
  it "pages with search_after, follows the PIT id and closes the PIT" do
    client = two_pages
    ids = [] of String
    Elasticsearch::Helpers.each_hit(client, index: "my_index", query: {"match_all" => {} of String => String}, size: 2) do |hit|
      ids << hit["_id"].as_s
    end

    ids.should eq ["1", "2", "3"]
    client.calls.should eq PIT_CALLS
    client.recorder.requests[1].params["allow_partial_search_results"].should eq "false"
    client.sent(1)["pit"].should eq JSON.parse(%({"id":"pit-1","keep_alive":"1m"}))
    client.sent(1)["sort"].should eq JSON.parse(%([{"_shard_doc":"asc"}]))
    client.sent(1)["query"].should eq JSON.parse(%({"match_all":{}}))
    client.sent(1)["search_after"]?.should be_nil
    client.sent(1)["track_total_hits"].should eq false
    client.sent(2)["pit"]["id"].should eq "pit-2"
    client.sent(2)["search_after"].should eq JSON.parse("[2]")
    client.sent(3)["search_after"].should eq JSON.parse("[3]")
    client.sent(4)["id"].should eq "pit-4"
  end

  it "keeps the caller's sort and appends the tiebreaker" do
    client = two_pages
    Elasticsearch::Helpers.each_hit(client, index: "my_index", sort: [{"n" => "desc"}]) { }
    client.sent(1)["sort"].should eq JSON.parse(%([{"n":"desc"},{"_shard_doc":"asc"}]))
  end

  it "closes the PIT when the block raises" do
    client = two_pages
    client.replies.delete_at(2, 2)
    expect_raises(Exception, "boom") do
      Elasticsearch::Helpers.each_hit(client, index: "my_index") { raise "boom" }
    end
    client.calls.should eq ["POST my_index/_pit", "GET _search", "DELETE _pit"]
    client.sent(2)["id"].should eq "pit-2"
  end

  it "closes the PIT when a search fails, keeping the search error" do
    client = ScriptedSearchClient.new
    client.reply(%({"id":"pit-1"}))
    client.replies << Elasticsearch::ConnectionError.new("search failed")
    client.replies << Elasticsearch::ConnectionError.new("close failed")
    expect_raises(Elasticsearch::ConnectionError, "search failed") do
      Elasticsearch::Helpers.each_hit(client, index: "my_index").to_a
    end
    client.calls.last.should eq "DELETE _pit"
  end

  it "keeps the original error when closing the PIT raises a non-client error" do
    client = two_pages
    client.replies.delete_at(2, 3)
    client.replies << JSON::ParseException.new("close failed", 1, 1)
    expect_raises(Exception, "boom") do
      Elasticsearch::Helpers.each_hit(client, index: "my_index") { raise "boom" }
    end
    client.calls.last.should eq "DELETE _pit"
  end

  it "returns a lazy Iterator that closes the PIT when exhausted" do
    client = two_pages
    hits = Elasticsearch::Helpers.each_hit(client, index: "my_index", size: 2)
    client.calls.should be_empty
    hits.map(&.["_id"].as_s).to_a.should eq ["1", "2", "3"]
    client.calls.should eq PIT_CALLS
  end

  it "closes an abandoned Iterator once" do
    client = two_pages
    client.replies.delete_at(2, 2)
    hits = Elasticsearch::Helpers.each_hit(client, index: "my_index")
    hits.first(1).to_a.size.should eq 1
    hits.close
    hits.close
    hits.next.should be_a Iterator::Stop
    client.calls.should eq ["POST my_index/_pit", "GET _search", "DELETE _pit"]
  end
end

describe "Elasticsearch::Helpers.scan" do
  it "scrolls through all pages and clears the latest scroll id" do
    client = ScriptedSearchClient.new
    client.reply(page([1], scroll: "s1"))
    client.reply(page([2], scroll: "s2"))
    client.reply(page([] of Int32, scroll: "s3"))
    client.reply("{}")
    ids = [] of String
    Elasticsearch::Helpers.scan(client, index: ["a", "b"], size: 1) { |hit| ids << hit["_id"].as_s }

    ids.should eq ["1", "2"]
    client.calls.should eq ["GET a,b/_search", "POST _search/scroll", "POST _search/scroll", "DELETE _search/scroll"]
    client.sent(2)["scroll_id"].should eq "s2"
    client.sent(3)["scroll_id"].should eq JSON.parse(%(["s3"]))
  end

  it "clears the scroll when the block raises" do
    client = ScriptedSearchClient.new
    client.reply(page([1], scroll: "s1"))
    client.reply("{}")
    expect_raises(Exception, "boom") do
      Elasticsearch::Helpers.scan(client, index: "my_index") { raise "boom" }
    end
    client.calls.should eq ["GET my_index/_search", "DELETE _search/scroll"]
  end

  it "raises ArgumentError without a request when no index is named" do
    client = ScriptedSearchClient.new
    [[] of String, "", [""], ","].each do |index|
      expect_raises(ArgumentError, "at least one index") do
        Elasticsearch::Helpers.scan(client, index: index) { }
      end
    end
    client.calls.should be_empty
  end

  it "sends _source only when given" do
    client = ScriptedSearchClient.new
    client.reply(page([] of Int32))
    client.reply(page([] of Int32))
    Elasticsearch::Helpers.scan(client, index: "a") { }
    Elasticsearch::Helpers.scan(client, index: "a", _source: false) { }

    client.sent(0).as_h.has_key?("_source").should be_false
    client.sent(1)["_source"].should eq false
  end

  it "drops empty index names" do
    client = ScriptedSearchClient.new
    client.reply(page([] of Int32))
    Elasticsearch::Helpers.scan(client, index: ["a", "", "b"]) { }
    client.calls.should eq ["GET a,b/_search"]
  end

  it "raises when a shard fails on a later page and clears the scroll" do
    client = ScriptedSearchClient.new
    client.reply(page([1], scroll: "s1"))
    client.reply(%({"_scroll_id":"s2","_shards":{"total":3,"successful":2,"failed":1},"hits":{"hits":[]}}))
    client.reply("{}")
    expect_raises(Elasticsearch::Helpers::ScanError, "1 of 3 shards") do
      Elasticsearch::Helpers.scan(client, index: "my_index") { }
    end
    client.calls.should eq ["GET my_index/_search", "POST _search/scroll", "DELETE _search/scroll"]
    client.sent(2)["scroll_id"].should eq JSON.parse(%(["s2"]))
  end

  it "keeps the original error when clearing the scroll raises a non-client error" do
    client = ScriptedSearchClient.new
    client.reply(page([1], scroll: "s1"))
    client.replies << JSON::ParseException.new("clear failed", 1, 1)
    expect_raises(Exception, "boom") do
      Elasticsearch::Helpers.scan(client, index: "my_index") { raise "boom" }
    end
    client.calls.last.should eq "DELETE _search/scroll"
  end
end
