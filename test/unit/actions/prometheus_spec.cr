require "http/server"
require "../support/fake_transport"

# Sends one request to a local server and returns {method, target, content type, body}.
private def wire_request(&)
  seen = [] of Tuple(String, String, String?, String)
  server = HTTP::Server.new do |ctx|
    request = ctx.request
    seen << {request.method, request.resource, request.headers["Content-Type"]?, request.body.try(&.gets_to_end) || ""}
    ctx.response.content_type = "application/json"
    ctx.response.print "{}"
  end
  address = server.bind_tcp "127.0.0.1", 0
  spawn { server.listen }
  Fiber.yield
  client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port})
  begin
    yield client
  ensure
    client.close
    server.close
  end
  seen.first
end

describe "Prometheus APIs" do
  it "builds the global and index-scoped GET paths" do
    client = Elasticsearch::Test::FakeClient.new
    client.prometheus.query({:query => "up", :time => "1", :limit => 2, :timeout => "3s"})
    request = client.recorder.last
    {request.method, request.path, request.body}.should eq({"GET", "_prometheus/api/v1/query", nil})
    request.params.should eq({"query" => "up", "time" => "1", "limit" => "2", "timeout" => "3s"})

    client.prometheus.query_range({:query => "up", :start => "1", :end => "2", :step => "1s", :index => "metrics-*"})
    client.recorder.last.path.should eq "_prometheus/metrics-%2A/api/v1/query_range"
    client.recorder.last.params.keys.should eq ["query", "start", "end", "step"]

    client.prometheus.series({:"match[]" => "up", :index => ["a", "b"]})
    client.recorder.last.path.should eq "_prometheus/a,b/api/v1/series"
    client.prometheus.labels
    client.recorder.last.path.should eq "_prometheus/api/v1/labels"
    client.prometheus.label_values({:name => "__name__", :index => "m"})
    client.recorder.last.path.should eq "_prometheus/m/api/v1/label/__name__/values"
    client.prometheus.metadata({:metric => "up", :limit_per_metric => 1})
    client.recorder.last.path.should eq "_prometheus/api/v1/metadata"
    client.recorder.last.params.should eq({"metric" => "up", "limit_per_metric" => "1"})
    client.prometheus.status_buildinfo
    client.recorder.last.path.should eq "_prometheus/api/v1/status/buildinfo"
  end

  it "repeats match[] in the query string" do
    method, target, _, body = wire_request do |client|
      client.prometheus.series({:"match[]" => ["up{job=\"a,b\"}", "down"], :limit => 1})
    end
    {method, body}.should eq({"GET", ""})
    target.should eq "/_prometheus/api/v1/series?match%5B%5D=up%7Bjob%3D%22a%2Cb%22%7D&match%5B%5D=down&limit=1"
  end

  it "sends a :body as a form-encoded POST" do
    method, target, content_type, body = wire_request do |client|
      client.prometheus.series({:index => "m", :body => {"match[]" => ["up", "down"], "start" => "1"}})
    end
    {method, target, content_type}.should eq({"POST", "/_prometheus/m/api/v1/series", "application/x-www-form-urlencoded"})
    body.should eq "match%5B%5D=up&match%5B%5D=down&start=1"

    wire_request { |client| client.prometheus.query({:body => "query=up"}) }[3].should eq "query=up"
  end

  it "rejects missing or invalid arguments without sending a request" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError, "'query'") { client.prometheus.query }
    expect_raises(ArgumentError, "'step'") { client.prometheus.query_range({:query => "up", :start => "1", :end => "2"}) }
    expect_raises(ArgumentError, "match[]") { client.prometheus.series({:"match[]" => [] of String}) }
    expect_raises(ArgumentError, "'query'") { client.prometheus.query({:body => {"time" => "1"}}) }
    expect_raises(ArgumentError, "name") { client.prometheus.label_values }
    expect_raises(ArgumentError, "index") { client.prometheus.labels({:index => "a/b"}) }
    expect_raises(ArgumentError, "bogus") { client.prometheus.labels({:bogus => "1"}) }
    client.recorder.requests.should be_empty
  end
end
