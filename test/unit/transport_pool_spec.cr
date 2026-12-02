require "../spec_helper"
require "http/server"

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

  it "raises IO::TimeoutError when the request timeout fires" do
    server, port = start_server(300.milliseconds) { |ctx| json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port, :request_timeout => "0.05"})
    expect_raises(IO::TimeoutError) { client.perform_request("GET", "_search") }
    client.close
    server.close
  end

  it "honours a per-request override and does not send it as a query param" do
    seen = ""
    server, port = start_server(200.milliseconds) { |ctx| seen = ctx.request.query.to_s; json_ok(ctx) }
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port})
    expect_raises(IO::TimeoutError) do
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
