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

describe "streaming perform_request" do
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
