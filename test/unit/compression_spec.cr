require "../spec_helper_base"
require "compress/gzip"
require "http/server"

# Runs against a local HTTP::Server, no Elasticsearch needed.
private class Received
  property headers = HTTP::Headers.new
  property body = Bytes.empty

  def text : String
    return String.new(body) unless headers["Content-Encoding"]? == "gzip"
    Compress::Gzip::Reader.open(IO::Memory.new(body), &.gets_to_end)
  end
end

private def with_server(settings = {:compression => true}, status = 200, &)
  received = Received.new
  server = HTTP::Server.new do |ctx|
    received.headers = ctx.request.headers
    io = IO::Memory.new
    ctx.request.body.try { |body| IO.copy(body, io) }
    received.body = io.to_slice
    ctx.response.status_code = status
    ctx.response.content_type = "application/json"
    ctx.response.headers["Content-Encoding"] = "gzip"
    Compress::Gzip::Writer.open(ctx.response.output, &.print(%({"errors":false})))
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => address.port}.merge(settings))
  begin
    yield client, received
  ensure
    client.close
    server.close
  end
end

private BULK_BODY = [{"index" => {"_id" => "1"}}, {"title" => "héllo"}]
private NDJSON    = %({"index":{"_id":"1"}}\n{"title":"héllo"}\n)

describe "Compression" do
  it "gzips a JSON request body and asks for gzip responses" do
    with_server do |client, received|
      client.perform_request("POST", "test/_search", body: {"size" => 1})
      received.headers["Content-Encoding"].should eq("gzip")
      received.headers["Accept-Encoding"].should contain("gzip")
      received.headers["Content-Length"].should eq(received.body.size.to_s)
      received.text.should eq(%({"size":1}))
    end
  end

  it "gzips bulk NDJSON, also through with_options" do
    with_server do |client, received|
      {client, client.with_options(opaque_id: "child")}.each do |c|
        c.bulk({:index => "test", :body => BULK_BODY})
        received.headers["Content-Encoding"].should eq("gzip")
        received.headers["Content-Type"].should eq("application/x-ndjson")
        received.text.should eq(NDJSON)
      end
    end
  end

  it "does not compress by default" do
    with_server({} of Symbol => Bool) do |client, received|
      client.bulk({:index => "test", :body => BULK_BODY})
      received.headers["Content-Encoding"]?.should be_nil
      String.new(received.body).should eq(NDJSON)
    end
  end

  it "sends no Content-Encoding without a body" do
    with_server do |client, received|
      client.perform_request("GET", "_cluster/health")
      received.headers["Content-Encoding"]?.should be_nil
      received.body.should be_empty
    end
  end

  it "leaves a body with its own Content-Encoding alone" do
    with_server do |client, received|
      client.perform_request("POST", "_search", body: {"size" => 1}, headers: {"Content-Encoding" => "identity"})
      received.headers["Content-Encoding"].should eq("identity")
      String.new(received.body).should eq(%({"size":1}))
    end
  end

  it "parses gzip responses, with compression on or off" do
    [{:compression => true}, {:compression => false}].each do |settings|
      with_server(settings) do |client, _|
        client.perform_request("GET", "_search")["errors"].as_bool.should be_false
      end
    end
  end

  it "decompresses error and streamed responses" do
    with_server(status: 400) do |client, _|
      error = expect_raises(Elasticsearch::BadRequestError) { client.perform_request("GET", "_search") }
      error.body.to_s.should contain("errors")
    end
    with_server do |client, _|
      client.perform_request("GET", "_search") { |response| response.body_io.gets_to_end }.should eq(%({"errors":false}))
    end
  end
end
