require "../spec_helper_base"
require "compress/gzip"
require "http/server"

# Runs against a local HTTP::Server, no Elasticsearch needed.

private LIMIT     = 1000
private TOO_LARGE = Elasticsearch::ResponseTooLargeError

private class Count
  property requests = 0
end

private def with_client(handler : HTTP::Server::Context ->, settings = {:max_response_size => LIMIT}, &)
  count = Count.new
  server = HTTP::Server.new do |ctx|
    count.requests += 1
    ctx.request.body.try &.gets_to_end
    begin
      handler.call(ctx)
    rescue IO::Error
      # the client hung up
    end
  end
  port = server.bind_tcp("127.0.0.1", 0).port
  spawn { server.listen }
  Fiber.yield
  client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1}.merge(settings))
  begin
    yield client, count
  ensure
    client.close
    server.close
  end
end

private def sized(size : Int32, status = 200)
  ->(ctx : HTTP::Server::Context) do
    ctx.response.status_code = status
    ctx.response.content_length = size
    ctx.response.print "x" * size
    nil
  end
end

private def chunked(chunks : Int32, status = 200)
  ->(ctx : HTTP::Server::Context) do
    ctx.response.status_code = status
    chunks.times do
      ctx.response.print "x" * 100
      ctx.response.flush
    end
    nil
  end
end

private def gzipped(size : Int32)
  ->(ctx : HTTP::Server::Context) do
    io = IO::Memory.new
    Compress::Gzip::Writer.open(io) { |writer| writer << "x" * size }
    ctx.response.headers["Content-Encoding"] = "gzip"
    ctx.response.content_length = io.size
    ctx.response.write(io.to_slice)
    nil
  end
end

private def events(*sizes)
  ->(ctx : HTTP::Server::Context) do
    ctx.response.content_type = "text/event-stream"
    sizes.each { |size| ctx.response.print %(data: "#{"x" * size}"\n\n) }
    nil
  end
end

private def stream(client) : Int32
  count = 0
  client.inference.stream_completion({:inference_id => "a", :body => {"input" => "hi"}}) { count += 1 }
  count
end

describe "Elasticsearch transport :max_response_size" do
  it "returns a body of exactly the limit and raises for a larger one" do
    with_client(sized(LIMIT)) do |client|
      client.perform_request("GET", "_search").body.as(String).bytesize.should eq LIMIT
    end
    with_client(sized(LIMIT + 1)) do |client, count|
      error = expect_raises(TOO_LARGE, ":max_response_size (1000 bytes)") { client.perform_request("GET", "_search") }
      error.limit.should eq LIMIT
      count.requests.should eq 1 # not retried
    end
  end

  it "counts chunked bodies" do
    with_client(chunked(10)) do |client|
      client.perform_request("GET", "_search").body.as(String).bytesize.should eq LIMIT
    end
    with_client(chunked(11)) do |client, count|
      expect_raises(TOO_LARGE) { client.perform_request("GET", "_search") }
      count.requests.should eq 1
    end
  end

  it "counts bytes after decompression" do
    with_client(gzipped(LIMIT)) do |client|
      client.perform_request("GET", "_search").body.should eq "x" * LIMIT
    end
    with_client(gzipped(100 * LIMIT)) do |client|
      expect_raises(TOO_LARGE) { client.perform_request("GET", "_search") }
    end
  end

  it "applies to error responses, with and without a block, and does not retry them" do
    [400, 503].each do |status|
      with_client(chunked(11, status)) do |client, count|
        expect_raises(TOO_LARGE) { client.perform_request("GET", "_search") }
        expect_raises(TOO_LARGE) { client.perform_request("GET", "_search") { } }
        count.requests.should eq 2
      end
    end
  end

  it "applies to requests with their own :request_timeout" do
    with_client(sized(LIMIT + 1)) do |client|
      expect_raises(TOO_LARGE) { client.perform_request("GET", "_search", {"request_timeout" => "5"}) }
    end
  end

  it "applies to namespace clients and with_options children" do
    with_client(sized(LIMIT + 1)) do |client|
      expect_raises(TOO_LARGE) { client.cluster.health }
      expect_raises(TOO_LARGE) { client.with_options(request_timeout: 5).perform_request("GET", "_search") }
    end
  end

  it "keeps the client usable after the error" do
    large = true
    handler = ->(ctx : HTTP::Server::Context) do
      (large ? chunked(50) : sized(2)).call(ctx)
      large = false
    end
    with_client(handler) do |client|
      expect_raises(TOO_LARGE) { client.perform_request("GET", "_search") }
      client.perform_request("GET", "_search").body.should eq "xx"
    end
  end

  it "does not count the Content-Length of a HEAD response" do
    handler = ->(ctx : HTTP::Server::Context) { ctx.response.content_length = 5 * LIMIT; nil }
    with_client(handler) do |client|
      client.perform_request("HEAD", "index").status.should eq 200
    end
  end

  it "decodes the charset of the response" do
    handler = ->(ctx : HTTP::Server::Context) do
      ctx.response.headers["Content-Type"] = "text/plain; charset=ISO-8859-1"
      ctx.response.write(Bytes[0x63, 0xE9])
      nil
    end
    with_client(handler) do |client|
      client.perform_request("GET", "_cat").body.should eq "cé"
    end
  end

  it "does not limit what the block of perform_request reads" do
    with_client(chunked(20)) do |client|
      client.perform_request("GET", "_search", &.body_io.gets_to_end).should eq "x" * (2 * LIMIT)
    end
  end

  it "limits each event of a streaming API, not the whole stream" do
    with_client(events(600, 600, 600)) { |client| stream(client).should eq 3 }
    with_client(events(600, 1100)) do |client, count|
      expect_raises(TOO_LARGE) { stream(client) }
      count.requests.should eq 1
    end
  end

  it "counts all lines of one event" do
    body = "data: [\n" + "data: 1,\n" * 200 + "data: 1]\n\n"
    expect_raises(TOO_LARGE) do
      Elasticsearch::Helpers::ServerSentEvents.each(IO::Memory.new(body), LIMIT) { }
    end
  end

  it "has no limit when nil or 0" do
    [nil, 0].each do |value|
      with_client(sized(5 * LIMIT), {:max_response_size => value}) do |client|
        client.config.max_response_size.should be_nil
        client.perform_request("GET", "_search").body.as(String).bytesize.should eq 5 * LIMIT
      end
    end
  end

  it "defaults to 512 MiB and accepts a numeric String" do
    Elasticsearch::API::Client.new({:host => "localhost"}).config.max_response_size.should eq 512 * 1024 * 1024
    Elasticsearch::API::Client.new({:max_response_size => "2048"}).config.max_response_size.should eq 2048
  end

  it "rejects nil for other settings" do
    expect_raises(ArgumentError, ":pool_size must not be nil") do
      Elasticsearch::API::Client.new({:host => "localhost", :pool_size => nil})
    end
  end

  it "rejects other values" do
    [-1, "abc", "1.5", "", true].each do |value|
      expect_raises(ArgumentError, ":max_response_size") do
        Elasticsearch::API::Client.new({:host => "localhost", :max_response_size => value})
      end
    end
  end

  it "applies to connections outside the pool, as used for sniffing" do
    with_client(sized(LIMIT + 1)) do |client|
      connection = client.pool.new_client(1.0)
      expect_raises(TOO_LARGE) { connection.exec("GET", "/_nodes/_all/http") }
      connection.close
    end
  end
end
