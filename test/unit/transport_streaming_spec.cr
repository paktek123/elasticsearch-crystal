require "../spec_helper_base"
require "http/server"

# Runs against a local HTTP::Server, no Elasticsearch needed.
private def with_client(settings = {} of Symbol => String | Int32 | Bool, handler : (HTTP::Server::Context ->)? = nil, &)
  peers = [] of String
  server = HTTP::Server.new do |ctx|
    peers << ctx.request.remote_address.to_s
    ctx.request.body.try &.gets_to_end
    ctx.response.content_type = "application/x-ndjson"
    next handler.call(ctx) if handler
    3.times do |i|
      ctx.response.print %({"part":#{i}}\n)
      ctx.response.flush
    end
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  base = {:host => "127.0.0.1", :port => address.port, :pool_size => 1}
  client = Elasticsearch::Test::Client.new(base.merge(settings))
  begin
    yield client, peers
  ensure
    client.close
    server.close
  end
end

# A leaked pool slot would block forever with :pool_size 1.
private def next_status(client)
  result = Channel(Int32).new(1)
  spawn { result.send(client.perform_request("GET", "_search").status) }
  select
  when status = result.receive
    status
  when timeout(3.seconds)
    fail "pool slot leaked"
  end
end

# A raw TCP server, so that requests can be counted and responses cut short.
# The handler gets the socket and the number of the request, starting at 1, and
# returns whether to keep the connection open.
private class Stub
  getter requests = 0
  getter connections = 0

  def initialize(&@handler : TCPSocket, Int32 -> Bool)
    @server = TCPServer.new("127.0.0.1", 0)
    spawn do
      while socket = @server.accept?
        @connections += 1
        spawn serve(socket)
      end
    end
  end

  def client(settings = {} of Symbol => String)
    base = {:host => "127.0.0.1", :port => @server.local_address.port, :pool_size => 1}
    Elasticsearch::Test::Client.new(base.merge(settings))
  end

  def close
    @server.close
  end

  private def serve(socket)
    while HTTP::Request.from_io(socket).is_a?(HTTP::Request)
      @requests += 1
      keep = @handler.call(socket, @requests)
      socket.flush
      break unless keep
    end
  rescue IO::Error
    # the client hung up
  ensure
    socket.close
  end
end

private def with_stub(handler : TCPSocket, Int32 -> Bool, settings = {} of Symbol => String, &)
  stub = Stub.new(&handler)
  client = stub.client(settings)
  begin
    yield client, stub
  ensure
    client.close
    stub.close
  end
end

private def respond(socket, body : String | Bytes, status = "200 OK", length = body.bytesize, encoding : String? = nil)
  socket << "HTTP/1.1 " << status << "\r\nContent-Length: " << length << "\r\n"
  socket << "Content-Encoding: " << encoding << "\r\n" if encoding
  socket << "\r\n"
  socket.write(body.to_slice)
end

private def gzip(text : String) : Bytes
  io = IO::Memory.new
  Compress::Gzip::Writer.open(io) { |writer| writer << text }
  io.to_slice
end

describe "streaming perform_request" do
  it "sends once and calls the block once when it raises on a reused connection" do
    handler = ->(socket : TCPSocket, _n : Int32) { respond(socket, "a\nb\n"); true }
    with_stub(handler) do |client, stub|
      client.perform_request("GET", "_search")
      calls = 0
      boom = Exception.new("boom")
      raised = expect_raises(Exception, "boom") do
        client.perform_request("GET", "_search") do |response|
          calls += 1
          response.body_io.gets
          raise boom
        end
      end
      raised.should be(boom)
      {calls, stub.requests, stub.connections}.should eq({1, 2, 1})
    end
  end

  it "sends a 4xx request once on a reused connection" do
    handler = ->(socket : TCPSocket, n : Int32) do
      respond(socket, "{}", n == 1 ? "200 OK" : "404 Not Found")
      true
    end
    with_stub(handler) do |client, stub|
      client.perform_request("GET", "_search")
      calls = 0
      expect_raises(Elasticsearch::NotFoundError) do
        client.perform_request("GET", "_search") { calls += 1 }
      end
      {calls, stub.requests, stub.connections}.should eq({0, 2, 1})
    end
  end

  it "does not replay after a read timeout mid-body on a reused connection" do
    handler = ->(socket : TCPSocket, n : Int32) do
      if n == 1
        respond(socket, "{}")
      else
        socket << "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n6\r\npart0\n\r\n"
        socket.flush
        sleep 500.milliseconds
      end
      true
    end
    with_stub(handler, {:request_timeout => "0.1"}) do |client, stub|
      client.perform_request("GET", "_search")
      calls = 0
      lines = [] of String
      expect_raises(Elasticsearch::ConnectionTimeout) do
        client.perform_request("GET", "_search") do |response|
          calls += 1
          while line = response.body_io.gets
            lines << line
          end
        end
      end
      lines.should eq ["part0"]
      {calls, stub.requests, stub.connections}.should eq({1, 2, 1})
    end
  end

  it "retries once when a pooled connection was closed by the server" do
    closing = ->(socket : TCPSocket, n : Int32) { respond(socket, "ok#{n}"); n != 1 }
    with_stub(closing) do |client, stub|
      client.perform_request("GET", "_search")
      calls = 0
      body = client.perform_request("GET", "_search") do |response|
        calls += 1
        response.body_io.gets_to_end
      end
      body.should eq "ok2"
      {calls, stub.connections}.should eq({1, 2})
    end
  end

  it "reads a Content-Length body and reuses the connection" do
    handler = ->(socket : TCPSocket, _n : Int32) { respond(socket, "a\nb\n"); true }
    with_stub(handler) do |client, stub|
      2.times do
        client.perform_request("GET", "_search", &.body_io.gets_to_end).should eq "a\nb\n"
      end
      stub.connections.should eq 1
    end
  end

  it "raises ConnectionError for a truncated Content-Length body and drops the connection" do
    handler = ->(socket : TCPSocket, n : Int32) do
      respond(socket, "part", length: n == 1 ? 100 : 4)
      n != 1
    end
    with_stub(handler) do |client, stub|
      expect_raises(Elasticsearch::ConnectionError, "96 bytes") do
        client.perform_request("GET", "_search") { |response| IO.copy(response.body_io, IO::Memory.new) }
      end
      # POST is never retried, so it needs a fresh connection
      client.perform_request("POST", "_search").status.should eq 200
      stub.connections.should eq 2
    end
  end

  it "decompresses a gzip body" do
    handler = ->(socket : TCPSocket, _n : Int32) { respond(socket, gzip("a\nb\n"), encoding: "gzip"); true }
    with_stub(handler) do |client, _|
      client.perform_request("GET", "_search", &.body_io.gets_to_end).should eq "a\nb\n"
    end
  end

  it "raises ConnectionError for a truncated gzip body" do
    data = gzip(String.build { |s| 1000.times { |i| s << i << '\n' } })
    half = data[0, data.size // 2]
    # cut off by the server, and complete on the wire but short of gzip data
    {data.size, half.size}.each do |length|
      handler = ->(socket : TCPSocket, _n : Int32) { respond(socket, half, length: length, encoding: "gzip"); false }
      with_stub(handler) do |client, _|
        expect_raises(Elasticsearch::ConnectionError) do
          client.perform_request("GET", "_search", &.body_io.gets_to_end)
        end
      end
    end
  end

  it "delivers a chunked body incrementally and returns the block's value" do
    received = Channel(Nil).new
    handler = ->(ctx : HTTP::Server::Context) do
      3.times do |i|
        ctx.response.puts "part#{i}"
        ctx.response.flush
        # the next part is only written once the client has this one
        select
        when received.receive
        when timeout(3.seconds)
          raise "client did not see part#{i}"
        end
      end
    end
    with_client(handler: handler) do |client, _|
      lines = client.perform_request("GET", "_search") do |response|
        response.status_code.should eq 200
        seen = [] of String
        while line = response.body_io.gets
          seen << line
          received.send(nil)
        end
        seen
      end
      lines.should eq ["part0", "part1", "part2"]
    end
  end

  it "reuses the connection after the body was read to the end" do
    with_client do |client, peers|
      client.perform_request("GET", "_search", &.body_io.gets_to_end)
      next_status(client).should eq 200
      peers.uniq.size.should eq 1
    end
  end

  it "discards the connection when the block stops early, breaks or raises" do
    with_client do |client, peers|
      client.perform_request("GET", "_search", &.body_io.gets)
      next_status(client).should eq 200
      [1].each do
        client.perform_request("GET", "_search") { break }
      end
      next_status(client).should eq 200
      # the caller's own IO errors are not rewritten
      expect_raises(IO::Error, "disk full") do
        client.perform_request("GET", "_search") { raise IO::Error.new("disk full") }
      end
      next_status(client).should eq 200
      expect_raises(Exception, "boom") do
        client.perform_request("GET", "_search", {:request_timeout => 5}) { raise "boom" }
      end
      next_status(client).should eq 200
      peers.uniq.size.should be >= 4
    end
  end

  it "does not allow reading the body after the block" do
    with_client do |client, _|
      body = client.perform_request("GET", "_search", &.body_io)
      expect_raises(IO::Error, /Closed/) { body.not_nil!.gets }
    end
  end

  it "raises the typed error without calling the block, honouring :ignore" do
    handler = ->(ctx : HTTP::Server::Context) do
      ctx.response.status_code = 404
      ctx.response.content_type = "application/json"
      ctx.response.print %({"error":{"type":"index_not_found_exception","reason":"no such index"}})
    end
    with_client(handler: handler) do |client, peers|
      called = false
      error = expect_raises(Elasticsearch::NotFoundError) do
        client.perform_request("GET", "_search") { called = true }
      end
      error.message.to_s.should contain("no such index")
      client.perform_request("GET", "_search", {:ignore => 404}) { called = true }.should be_nil
      called.should be_false
      peers.uniq.size.should eq 1 # error bodies are drained, so the socket is reused
    end
  end

  it "sends the same headers and checks the product" do
    seen = HTTP::Headers.new
    handler = ->(ctx : HTTP::Server::Context) do
      seen = ctx.request.headers.dup
      ctx.response.print "{}"
    end
    settings = {:compatibility_version => 8, :user => "u", :password => "p", :allow_insecure_auth => true, :scheme => "http"}
    with_client(settings, handler) do |client, _|
      expect_raises(Elasticsearch::UnsupportedProductError) do
        client.perform_request("GET", "_search", {:opaque_id => "abc"}) { fail "block called" }
      end
      seen["X-Opaque-Id"].should eq "abc"
      seen["Accept"].should contain("compatible-with=8")
      seen["Authorization"].should start_with("Basic ")
    end
  end

  it "applies :request_timeout while the body is being read" do
    handler = ->(ctx : HTTP::Server::Context) do
      ctx.response.puts "part0"
      ctx.response.flush
      sleep 300.milliseconds
    end
    with_client(handler: handler) do |client, _|
      expect_raises(Elasticsearch::ConnectionTimeout) do
        client.perform_request("GET", "_search", {:request_timeout => 0.05}, &.body_io.gets_to_end)
      end
    end
  end
end
