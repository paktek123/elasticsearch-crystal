require "http/server"
require "../support/fake_transport"
require "../support/recording_server"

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

  it "builds the three remote_write paths" do
    client = Elasticsearch::Test::FakeClient.new
    client.prometheus.remote_write({:body => "x"})
    request = client.recorder.last
    {request.method, request.path, request.body}.should eq({"POST", "_prometheus/api/v1/write", "x"})
    request.headers.should eq({"Content-Type" => "application/x-protobuf", "Accept" => "text/plain"})

    client.prometheus.remote_write({:body => "x", :dataset => "app"})
    client.recorder.last.path.should eq "_prometheus/metrics/app/api/v1/write"
    client.prometheus.remote_write({:body => "x", :dataset => "a/b", :namespace => "prod", :snappy => true})
    request = client.recorder.last
    request.path.should eq "_prometheus/metrics/a%2Fb/prod/api/v1/write"
    request.params.should be_empty
    request.headers.not_nil!["Content-Encoding"].should eq "snappy"
  end

  it "sends the remote_write bytes unchanged, never gzipped" do
    payload = Bytes[0x0a, 0x00, 0xff, 0xfe, 0x80, 0x0d, 0x0a, 0xc3]
    seen = [] of {Bytes, HTTP::Headers}
    record = ->(headers : HTTP::Headers, body : Bytes) do
      seen << {body.dup, headers}
      nil
    end
    RecordingServer.open(record) do |port|
      settings = {:host => "127.0.0.1", :port => port}
      compressing = settings.merge({:compression => true, :compatibility_version => 9, :verify_product => 0})
      [settings, compressing, settings.merge({:server_mode => :serverless})].each do |options|
        client = Elasticsearch::API::Client.new(options)
        begin
          client.prometheus.remote_write({:body => payload})
          client.prometheus.remote_write({:body => String.new(payload), :snappy => true})
        ensure
          client.close
        end
      end
    end
    seen.map(&.first).should eq [payload] * 6
    seen.map(&.last["Content-Encoding"]?).should eq [nil, "snappy", "identity", "snappy", "identity", "snappy"]
    seen.map(&.last["Content-Type"]).uniq.should eq ["application/x-protobuf"]
    seen.map(&.last["Accept"]).uniq.should eq ["text/plain"]
  end

  it "rejects invalid remote_write arguments without sending a request" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError, "'body'") { client.prometheus.remote_write }
    expect_raises(ArgumentError, "'body'") { client.prometheus.remote_write({:body => ""}) }
    expect_raises(ArgumentError, "'body'") { client.prometheus.remote_write({:body => Bytes.empty}) }
    expect_raises(ArgumentError, "'dataset'") { client.prometheus.remote_write({:body => "x", :namespace => "n"}) }
    expect_raises(ArgumentError, "'dataset'") { client.prometheus.remote_write({:body => "x", :dataset => ""}) }
    expect_raises(ArgumentError, "'namespace'") { client.prometheus.remote_write({:body => "x", :dataset => "d", :namespace => " "}) }
    expect_raises(ArgumentError, "bogus") { client.prometheus.remote_write({:body => "x", :bogus => "1"}) }
    client.recorder.requests.should be_empty
  end
end
