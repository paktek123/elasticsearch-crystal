require "../spec_helper_base"
require "http/server"

# Runs against local servers, no Elasticsearch needed.

# Keeps connections open and records the client address of every request.
private def start_server(peers : Array(String))
  server = HTTP::Server.new do |ctx|
    peers << ctx.request.remote_address.to_s
    ctx.request.body.try &.gets_to_end
    ctx.response.content_type = "application/json"
    ctx.response.print %({"ok":true})
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  {server, address.port}
end

# Closes each connection `after` its first response, like an idle timeout.
private def start_closing_server(after : Time::Span, received : Array(String))
  server = TCPServer.new("127.0.0.1", 0)
  spawn do
    while socket = server.accept?
      spawn serve_once(socket, after, received)
    end
  end
  {server, server.local_address.port}
end

private def serve_once(socket : TCPSocket, after : Time::Span, received : Array(String))
  if (request = HTTP::Request.from_io(socket)).is_a?(HTTP::Request)
    request.body.try &.gets_to_end
    received << request.method
    socket << "HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: 2\r\n\r\n{}"
    socket.flush
    sleep after
  end
  socket.close
end

private def client_for(port : Int32, max_idle_time = nil)
  settings = {:host => "127.0.0.1", :port => port} of Symbol => String | Int32
  settings[:max_idle_time] = max_idle_time if max_idle_time
  Elasticsearch::Test::Client.new(settings)
end

private def post(client)
  client.perform_request("POST", "_bulk", body: "{}\n").status
end

private def stream_post(client)
  client.perform_request("POST", "_search", body: "{}") { |response| response.body_io.gets_to_end }
end

describe "Elasticsearch transport :max_idle_time" do
  it "sends a POST on a new connection after the server closed the idle one" do
    received = [] of String
    server, port = start_closing_server(100.milliseconds, received)
    client = client_for(port, "0.05")
    client.perform_request("GET", "_search").status.should eq 200
    sleep 300.milliseconds
    post(client).should eq 200
    received.should eq ["GET", "POST"]
    client.close
    server.close
  end

  it "does the same for the streaming form" do
    received = [] of String
    server, port = start_closing_server(100.milliseconds, received)
    client = client_for(port, "0.05")
    stream_post(client)
    sleep 300.milliseconds
    stream_post(client)
    received.should eq ["POST", "POST"]
    client.close
    server.close
  end

  {"GET", "HEAD", "PUT", "DELETE", "POST"}.each do |method|
    it "reopens a connection idle for too long before a #{method}" do
      peers = [] of String
      server, port = start_server(peers)
      client = client_for(port, "0.05")
      post(client)
      sleep 200.milliseconds
      client.perform_request(method, "logs").status.should eq 200
      peers.uniq.size.should eq 2
      client.close
      server.close
    end
  end

  it "reuses a connection within the limit, by default too" do
    [nil, "30"].each do |limit|
      peers = [] of String
      server, port = start_server(peers)
      client = client_for(port, limit)
      post(client)
      sleep 100.milliseconds
      post(client)
      stream_post(client)
      peers.size.should eq 3
      peers.uniq.size.should eq 1
      client.close
      server.close
    end
  end

  it "keeps idle connections when set to 0" do
    peers = [] of String
    server, port = start_server(peers)
    client = client_for(port, 0)
    post(client)
    sleep 100.milliseconds
    post(client)
    peers.uniq.size.should eq 1
    client.close
    server.close
  end

  it "applies to every node of :hosts" do
    first = [] of String
    second = [] of String
    server_a, port_a = start_server(first)
    server_b, port_b = start_server(second)
    client = Elasticsearch::Test::Client.new({
      :hosts         => ["http://127.0.0.1:#{port_a}", "http://127.0.0.1:#{port_b}"],
      :max_idle_time => "0.05",
    })
    2.times { post(client) }
    sleep 200.milliseconds
    2.times { post(client) }
    first.uniq.size.should eq 2
    second.uniq.size.should eq 2
    client.close
    server_a.close
    server_b.close
  end

  it "defaults to 50 seconds" do
    client_for(9200).config.max_idle_time.should eq 50.0
  end

  it "raises ArgumentError for an invalid value when the client is built" do
    [-1, "-0.5", "soon", "", "Infinity", "NaN", false].each do |value|
      expect_raises(ArgumentError, ":max_idle_time") do
        Elasticsearch::API::Client.new({:host => "127.0.0.1", :max_idle_time => value})
      end
    end
  end
end
