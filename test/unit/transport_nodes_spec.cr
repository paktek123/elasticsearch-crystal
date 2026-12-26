require "../spec_helper_base"
require "http/server"
require "socket"

# Runs against local HTTP::Server stubs, no Elasticsearch needed.
private def with_node(name : String, hits : Array(String), &)
  server = HTTP::Server.new do |ctx|
    hits << name
    ctx.response.content_type = "application/json"
    ctx.response.status_code = 503 if ctx.request.path == "/unavailable"
    ctx.response.print "{}"
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  begin
    yield "http://127.0.0.1:#{address.port}"
  ensure
    server.close
  end
end

# A URL that refuses connections.
private def down_url : String
  server = TCPServer.new("127.0.0.1", 0)
  port = server.local_address.port
  server.close
  "http://127.0.0.1:#{port}"
end

private def client_for(urls : Array(String), settings = {} of Symbol => String)
  Elasticsearch::Test::Client.new({:hosts => urls}.merge(settings))
end

private def get(client)
  client.perform_request("GET", "_search").status
end

private def stream(client)
  client.perform_request("GET", "_search") { |response| response.body_io.gets_to_end }
end

# Makes the client's clock move only when `now` is changed.
private class FakeClock
  property now = Time::Span.zero

  def initialize(client)
    client.node_pool.clock = -> { @now }
  end
end

describe "Elasticsearch transport with :hosts" do
  it "rotates round-robin for every form of request" do
    hits = [] of String
    with_node("a", hits) do |a|
      with_node("b", hits) do |b|
        client = client_for([a, b])
        get(client)
        stream(client)
        client.perform_request("GET", "_search", {"request_timeout" => "5"})
        client.perform_request("GET", "_search", {"request_timeout" => "5"}) { |r| r.body_io.gets_to_end }
        hits.each_cons_pair { |x, y| x.should_not eq(y) }
        hits.size.should eq(4)
        client.close
      end
    end
  end

  it "skips a dead node, tries it again after the backoff and doubles the backoff" do
    hits = [] of String
    with_node("a", hits) do |a|
      client = client_for([a, down_url], {:max_retries => "0"})
      clock = FakeClock.new(client)
      live, down = client.node_pool.nodes

      failures = 0
      4.times do
        get(client)
      rescue Elasticsearch::ConnectionError
        failures += 1
      end
      failures.should eq(1)
      down.dead_until.should eq(1.second)

      clock.now = 1.second
      expect_raises(Elasticsearch::ConnectionError) { 2.times { stream(client) } }
      down.failures.should eq(2)
      down.dead_until.should eq(3.seconds)
      live.failures.should eq(0)
      client.close
    end
  end

  it "caps the backoff and resets the failure count after a success" do
    hits = [] of String
    with_node("a", hits) do |a|
      client = client_for([a], {:dead_node_backoff_factor => "2", :max_dead_node_backoff => "5"})
      clock = FakeClock.new(client)
      nodes = client.node_pool
      node = nodes.nodes.first
      [2, 4, 5, 5].each do |seconds|
        nodes.mark_dead(node)
        node.dead_until.should eq(seconds.seconds)
      end
      get(client).should eq(200)
      node.failures.should eq(0)
      node.dead_until.should be_nil
    end
  end

  it "uses the node due back soonest when all are dead" do
    client = client_for([down_url, down_url], {:max_retries => "0"})
    FakeClock.new(client)
    first, second = client.node_pool.nodes
    2.times { expect_raises(Elasticsearch::ConnectionError) { get(client) } }
    {first.failures, second.failures}.should eq({1, 1})
    second.dead_until = 500.milliseconds
    client.node_pool.next_node.should be(second)
    expect_raises(Elasticsearch::ConnectionError) { get(client) }
    second.failures.should eq(2)
  end

  it "does not mark a node dead for an error status or an error of the caller's block" do
    hits = [] of String
    with_node("a", hits) do |a|
      client = client_for([a])
      expect_raises(Elasticsearch::ApiError) { client.perform_request("GET", "unavailable") }
      expect_raises(IO::Error, "disk full") do
        client.perform_request("GET", "_search") { raise IO::Error.new("disk full") }
      end
      client.node_pool.nodes.first.failures.should eq(0)
    end
  end

  it "marks a node dead when the connection drops while the body is streamed" do
    server = TCPServer.new("127.0.0.1", 0)
    spawn do
      if socket = server.accept?
        HTTP::Request.from_io(socket)
        socket << "HTTP/1.1 200 OK\r\nContent-Length: 10\r\n\r\nabc"
        socket.close
      end
    end
    client = client_for(["http://127.0.0.1:#{server.local_address.port}"])
    expect_raises(Elasticsearch::ConnectionError) { stream(client) }
    client.node_pool.nodes.first.failures.should eq(1)
    client.close
    server.close
  end

  it "keeps the node list in with_options children and closes every node" do
    client = client_for(["http://a:9201", "http://b"])
    child = client.with_options(opaque_id: "x")
    child.config.inspect.should contain("http://a:9201 http://b:9200")
    child.node_pool.nodes.map { |n| {n.pool.host, n.pool.port} }.should eq([{"a", 9201}, {"b", 9200}])
    nodes = client.node_pool.nodes
    client.close
    nodes.each do |node|
      expect_raises(Elasticsearch::Transport::Pool::PoolClosedError) { node.pool.checkout }
    end
  end

  it "rejects invalid settings" do
    expect_raises(ArgumentError, "non-empty") { client_for([] of String) }
    ["a:9200", "ftp://a", "http://", "http://a:x", "http://a/path", "http://a?q=1"].each do |url|
      expect_raises(ArgumentError, "not a valid URL") { client_for([url]) }
    end
    expect_raises(ArgumentError, "same scheme") { client_for(["http://a", "https://b"]) }
    expect_raises(ArgumentError, "same scheme") { client_for(["http://a"], {:scheme => "https"}) }
    error = expect_raises(ArgumentError, "userinfo") { client_for(["http://a", "http://u:sekret@b"]) }
    error.message.to_s.should_not contain("sekret")
    expect_raises(ArgumentError, "plain http") { client_for(["http://a"], {:api_key => "k"}) }
    {:host, :port, :url, :cloud_id}.each do |key|
      expect_raises(ArgumentError, "cannot be combined") { client_for(["http://a"], {key => "1"}) }
    end
    expect_raises(ArgumentError, ":max_dead_node_backoff") { client_for(["http://a"], {:max_dead_node_backoff => "-1"}) }
  end
end
