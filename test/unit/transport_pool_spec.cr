require "../spec_helper_base"
require "http/server"
require "base64"

# Runs against a local HTTP::Server, no Elasticsearch needed.
private def start_server(delay = 0.seconds, &handler : HTTP::Server::Context ->)
  server = HTTP::Server.new do |ctx|
    sleep delay if delay > 0.seconds
    handler.call(ctx)
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  {server, address.port}
end

private def json_ok(ctx)
  ctx.request.body.try &.gets_to_end # drain the body so the socket stays reusable
  ctx.response.content_type = "application/json"
  ctx.response.print %({"ok":true,"query":"#{ctx.request.query}"})
end

describe "Elasticsearch transport pool" do
  it "reuses one socket for sequential requests" do
    peers = Set(String).new
    server, port = start_server { |ctx| peers << ctx.request.remote_address.to_s; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    3.times { client.perform_request("GET", "_search").status.should eq 200 }
    peers.size.should eq 1 # one client socket served all three requests
    client.close
    server.close
  end

  it "raises Elasticsearch::ConnectionTimeout when the request timeout fires" do
    server, port = start_server(300.milliseconds) { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :request_timeout => "0.05"})
    expect_raises(Elasticsearch::ConnectionTimeout) { client.perform_request("GET", "_search") }
    client.close
    server.close
  end

  it "honours a per-request override and does not send it as a query param" do
    seen = ""
    server, port = start_server(200.milliseconds) { |ctx| seen = ctx.request.query.to_s; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    expect_raises(Elasticsearch::ConnectionTimeout) do
      client.perform_request("GET", "_search", {:request_timeout => 0.05, :q => "a"})
    end
    client.perform_request("GET", "_search", {:request_timeout => 5, :q => "a"}).status.should eq 200
    seen.should eq "q=a"
    client.close
    server.close
  end

  it "retries once on a fresh connection when a pooled one was closed" do
    served = 0
    server = TCPServer.new("127.0.0.1", 0)
    port = server.local_address.port
    spawn do
      while sock = server.accept?
        served += 1
        spawn do
          # answer exactly one request, then close the (keep-alive) socket
          req = HTTP::Request.from_io(sock)
          if req.is_a?(HTTP::Request)
            body = %({"ok":true})
            sock << "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: #{body.bytesize}\r\n\r\n#{body}"
            sock.flush
          end
          sock.close
        end
      end
    end

    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    client.perform_request("GET", "_search").status.should eq 200
    sleep 50.milliseconds # let the server close the idle socket
    client.perform_request("GET", "_search").status.should eq 200
    served.should eq 2
    client.close
    server.close
  end

  it "rejects an invalid :pool_size with ArgumentError" do
    [0, "many"].each do |size|
      client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => 9200, :pool_size => size})
      expect_raises(ArgumentError) { client.pool }
    end
  end

  it "close shuts pooled connections" do
    server, port = start_server { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    client.perform_request("GET", "_search")
    client.close
    expect_raises(Exception, /closed/) { client.perform_request("GET", "_search") }
    server.close
  end

  it "is safe from many fibers and never opens more than pool_size sockets" do
    peers = Set(String).new
    server, port = start_server(20.milliseconds) { |ctx| peers << ctx.request.remote_address.to_s; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 2})
    done = Channel(Int32).new
    8.times { spawn { done.send(client.perform_request("GET", "_search").status) } }
    8.times { done.receive.should eq 200 }
    peers.size.should be <= 2
    client.close
    server.close
  end

  it "accepts :request_timeout on API actions without sending it to the server" do
    seen = ""
    server, port = start_server { |ctx| seen = ctx.request.query.to_s; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    client.search({:index => "logs", :request_timeout => 30, :q => "a"})
    seen.should_not contain("request_timeout")
    client.close
    server.close
  end
end

describe "Elasticsearch transport pool slots" do
  it "wakes a waiting fiber when a per-request override discards the lease" do
    server, port = start_server(20.milliseconds) { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1})
    done = Channel(Int32).new
    2.times { spawn { done.send(client.perform_request("GET", "_search", {:request_timeout => 5}).status) } }
    select
    when s = done.receive
      s.should eq 200
    when timeout(3.seconds)
      fail "first request did not finish"
    end
    select
    when s = done.receive
      s.should eq 200
    when timeout(3.seconds)
      fail "second request hung after the first lease was discarded"
    end
    client.close
    server.close
  end

  it "does not hang the next request after a timeout with pool_size 1" do
    server, port = start_server(300.milliseconds) { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1})
    errors = Channel(Exception?).new
    2.times do
      spawn do
        begin
          client.perform_request("GET", "_search", {:request_timeout => "0.01"})
          errors.send(nil)
        rescue ex
          errors.send(ex)
        end
      end
    end
    2.times do
      select
      when ex = errors.receive
        ex.should be_a(Elasticsearch::ConnectionTimeout)
      when timeout(3.seconds)
        fail "request hung"
      end
    end
    client.close
    server.close
  end

  it "releases the lease when the response is not valid HTTP" do
    served = 0
    server = TCPServer.new("127.0.0.1", 0)
    port = server.local_address.port
    spawn do
      while sock = server.accept?
        served += 1
        n = served
        spawn do
          HTTP::Request.from_io(sock)
          if n == 1
            sock << "garbage\r\n\r\n"
          else
            body = %({"ok":true})
            sock << "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: #{body.bytesize}\r\n\r\n#{body}"
          end
          sock.flush
          sock.close
        end
      end
    end
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1})
    expect_raises(Exception) { client.perform_request("GET", "_search") }
    result = Channel(Int32).new
    spawn { result.send(client.perform_request("GET", "_search").status) }
    select
    when s = result.receive
      s.should eq 200
    when timeout(3.seconds)
      fail "pool slot leaked after a malformed response"
    end
    client.close
    server.close
  end

  it "wakes fibers blocked in checkout when the pool is closed" do
    server, port = start_server(200.milliseconds) { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1})
    spawn { client.perform_request("GET", "_search") rescue nil }
    Fiber.yield
    result = Channel(Exception?).new
    spawn do
      begin
        client.perform_request("GET", "_search")
        result.send(nil)
      rescue ex
        result.send(ex)
      end
    end
    Fiber.yield
    client.close
    select
    when ex = result.receive
      ex.should be_a(Elasticsearch::Transport::Pool::PoolClosedError)
    when timeout(3.seconds)
      fail "waiter was not woken by close"
    end
    server.close
  end

  it "uses the TLS context, host and port from the client config" do
    https = Elasticsearch::Test::Client.new({:host => "es.example.com", :port => 9243, :scheme => "https"})
    https.pool.tls.should_not be_nil
    https.pool.host.should eq "es.example.com"
    https.pool.port.should eq 9243
    plain = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => 9200})
    plain.pool.tls.should be_nil

    cloud_id = "demo:#{Base64.strict_encode("example.es.io$abc123")}"
    cloud = Elasticsearch::Test::Client.new({:cloud_id => cloud_id})
    cloud.pool.host.should eq "abc123.example.es.io"
    cloud.pool.port.should eq 443
    cloud.pool.tls.should_not be_nil
  end

  it "does not let a per-request timeout stick to pooled connections" do
    delay = 0.seconds
    server, port = start_server { |ctx| sleep delay if delay > 0.seconds; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 1})
    client.perform_request("GET", "_search").status.should eq 200 # leaves an idle pooled socket
    delay = 300.milliseconds
    expect_raises(Elasticsearch::ConnectionTimeout) do
      client.perform_request("GET", "_search", {:request_timeout => 0.05})
    end
    # the override ran on its own connection: the pool is not blocked and has no short timeout
    client.perform_request("GET", "_search").status.should eq 200
    client.close
    server.close
  end
end
