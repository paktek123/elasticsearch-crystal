require "http/server"
require "../spec_helper_base"

alias ESResponse = Elasticsearch::API::Common::Response

describe "Response metadata" do
  it "exposes status, headers and body" do
    headers = HTTP::Headers{"X-Foo" => "bar"}
    r = ESResponse.new(200, JSON.parse(%({"hits":{"total":1}})), headers)
    r.status.should eq 200
    r.headers["X-Foo"].should eq "bar"
    r.body.should be_a(JSON::Any)
    r.warnings.should be_empty
  end

  it "delegates [] and []? to the JSON body" do
    r = ESResponse.new(200, JSON.parse(%({"hits":{"total":1}})), HTTP::Headers.new)
    r["hits"]["total"].as_i.should eq 1
    r["missing"]?.should be_nil
  end

  it "raises on [] for a non-JSON body" do
    r = ESResponse.new(200, "plain", HTTP::Headers.new)
    expect_raises(Exception) { r["x"] }
  end

  it "parses Warning headers, one entry per header" do
    headers = HTTP::Headers.new
    headers.add "Warning", %(299 Elasticsearch-7.10.0-abc "[types removal] Specifying types is deprecated." "Mon, 01 Jan 2024 00:00:00 GMT")
    headers.add "Warning", %(299 Elasticsearch-7.10.0-abc "Quoted \\"thing\\" is deprecated")
    r = ESResponse.new(200, "", headers)
    r.warnings.should eq [
      "[types removal] Specifying types is deprecated.",
      %(Quoted "thing" is deprecated),
    ]
  end

  it "keeps unparseable Warning values verbatim" do
    headers = HTTP::Headers{"Warning" => "weird"}
    ESResponse.new(200, "", headers).warnings.should eq ["weird"]
  end

  it "keeps every warning of a folded Warning header" do
    headers = HTTP::Headers.new
    headers.add "Warning", %(299 Elasticsearch-7.17.0-abc "[types removal] a" "Mon, 01 Jan 2024 00:00:00 GMT", 299 Elasticsearch-7.17.0-abc "second, folded")
    ESResponse.new(200, "", headers).warnings.should eq ["[types removal] a", "second, folded"]
  end

  it "raises NotJsonError for [] on a non-JSON body" do
    expect_raises(Elasticsearch::API::Common::NotJsonError, /status 200/) do
      ESResponse.new(200, "plain", HTTP::Headers.new)["x"]
    end
  end
end

# Transport path, against a local stub server. No Elasticsearch needed.
module ResponseMetaHelper
  REQUESTS = [] of String

  def self.with_server(content_type : String?, warning : String? = nil, &)
    server = HTTP::Server.new do |ctx|
      ctx.request.body.try &.gets_to_end # like Elasticsearch, consume the request body
      REQUESTS << "#{ctx.request.method} #{ctx.request.resource}"
      ctx.response.content_type = content_type if content_type
      ctx.response.headers["Warning"] = warning if warning
      ctx.response.print %({"count":3})
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    REQUESTS.clear
    begin
      yield Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port})
    ensure
      server.close
    end
  end
end

describe "Response metadata through the transport" do
  it "returns only the body from plain actions and the Response from *_with_meta" do
    ResponseMetaHelper.with_server("application/json; charset=utf-8") do |client|
      client.count({:index => "i"}).as(JSON::Any)["count"].as_i.should eq 3
      r = client.count_with_meta({:index => "i"})
      r.status.should eq 200
      r["count"].as_i.should eq 3
    end
  end

  it "keeps plain actions assignable to JSON::Any | String (compile-time check)" do
    ResponseMetaHelper.with_server("application/json") do |client|
      a : JSON::Any | String = client.search({:index => "i"})
      b : JSON::Any | String = client.count({:index => "i"})
      c : JSON::Any | String = client.get({:index => "i", :id => "1"})
      d : JSON::Any | String = client.index({:index => "i", :type => "_doc", :id => "1", :body => {"a" => "b"}})
      e : JSON::Any | String = client.bulk({:body => "{}\n"})
      [a, b, c, d, e].size.should eq 5
    end
  end

  it "never sends :meta (or anything meta related) in the query string" do
    ResponseMetaHelper.with_server("application/json") do |client|
      client.search_with_meta({:index => "i"})
      client.get_with_meta({:index => "i", :id => "1"})
      ResponseMetaHelper::REQUESTS.each { |r| r.should_not contain("meta") }
    end
  end

  it "does not raise without a Content-Type and keeps a String body" do
    ResponseMetaHelper.with_server(nil) do |client|
      r = client.count_with_meta({:index => "i"})
      r.body.should be_a(String)
    end
  end

  it "parses JSON with a charset suffix and exposes warnings" do
    warning = %(299 Elasticsearch-7.17.0-abc "[types removal] deprecated" "Mon, 01 Jan 2024 00:00:00 GMT")
    ResponseMetaHelper.with_server("application/json; charset=UTF-8", warning) do |client|
      r = client.count_with_meta({:index => "i"})
      r.body.should be_a(JSON::Any)
      r.warnings.should eq ["[types removal] deprecated"]
    end
  end

  it "logs each warning once at warn level" do
    warning = %(299 Elasticsearch-7.17.0-abc "[types removal] deprecated" "Mon, 01 Jan 2024 00:00:00 GMT")
    backend = Log::MemoryBackend.new
    Log.setup(:warn, backend)
    ResponseMetaHelper.with_server("application/json", warning) do |client|
      client.count({:index => "i"})
    end
    backend.entries.count(&.message.includes?("[types removal] deprecated")).should eq 1
    Log.setup(:none)
  end

  it "rejects :meta on plain actions" do
    ResponseMetaHelper.with_server("application/json") do |client|
      expect_raises(ArgumentError) { client.count({:index => "i", :meta => true}) }
    end
  end
end
