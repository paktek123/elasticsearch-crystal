require "../spec_helper_base"
require "http/server"
require "socket"

# Runs against local stubs, no Elasticsearch needed.

# A node answering every request with `status`, recording "name method" in `hits`.
private def with_node(name : String, hits : Array(String), status = 200, delay = 0.seconds, &)
  server = HTTP::Server.new do |ctx|
    hits << "#{name} #{ctx.request.method}"
    ctx.request.body.try &.gets_to_end
    sleep delay if delay > 0.seconds
    ctx.response.content_type = "application/json"
    ctx.response.status_code = status
    ctx.response.print %({"node":"#{name}"}) unless ctx.request.method == "HEAD"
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

# A node that reads each request and hangs up without answering.
private def with_dropping_node(hits : Array(String), &)
  server = TCPServer.new("127.0.0.1", 0)
  spawn do
    while socket = server.accept?
      if request = HTTP::Request.from_io(socket).as?(HTTP::Request)
        hits << "drop #{request.method}"
      end
      socket.close
    end
  end
  begin
    yield "http://127.0.0.1:#{server.local_address.port}"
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

private def client_for(urls : Array(String), settings = {} of Symbol => Int32)
  Elasticsearch::Test::Client.new({:hosts => urls}.merge(settings))
end

# Makes the next request go to the first node.
private def start_at_first(client)
  nodes = client.node_pool
  until nodes.next_node.same?(nodes.nodes.last)
  end
  client
end

private def request(client, method)
  client.perform_request(method, "idx/_doc/1")
end

private def stream(client, method = "GET")
  client.perform_request(method, "idx/_search") { |response| response.body_io?.try(&.gets_to_end) }
end

private class RecordingHook < Elasticsearch::Instrumentation
  getter before = 0
  getter outcomes = [] of {Int32?, Bool}

  def before_request(event : Elasticsearch::RequestEvent) : Nil
    @before += 1
  end

  def after_request(event : Elasticsearch::RequestEvent) : Nil
    @outcomes << {event.status, !event.error.nil?}
  end
end

describe "Elasticsearch transport retries" do
  it "fails over to the next node when one is down, for every method and form" do
    hits = [] of String
    with_node("up", hits) do |up|
      ["GET", "HEAD", "PUT", "DELETE", "POST"].each do |method|
        client = start_at_first(client_for([down_url, up]))
        request(client, method).status.should eq(200)
        client.close
      end
      client = start_at_first(client_for([down_url, up]))
      stream(client, "POST").should eq(%({"node":"up"}))
      start_at_first(client).perform_request("POST", "_search", {"request_timeout" => "5"}).status.should eq(200)
      hits.size.should eq(7)
    end
  end

  it "retries the listed statuses on the next node" do
    hits = [] of String
    with_node("bad", hits, 503) do |bad|
      with_node("good", hits) do |good|
        client = start_at_first(client_for([bad, good]))
        request(client, "GET").status.should eq(200)
        stream(start_at_first(client)).should eq(%({"node":"good"}))
        hits.should eq(["bad GET", "good GET", "bad GET", "good GET"])
      end
    end
  end

  it "raises the last error after max_retries retries" do
    hits = [] of String
    with_node("a", hits, 503) do |a|
      client = client_for([a])
      expect_raises(Elasticsearch::ApiError, "503") { request(client, "GET") }
      expect_raises(Elasticsearch::ApiError, "503") { stream(client) }
      hits.size.should eq(8)
    end
    client = client_for([down_url], {:max_retries => 2})
    expect_raises(Elasticsearch::ConnectionError) { request(client, "GET") }
    client.node_pool.nodes.first.failures.should eq(3)
  end

  it "does not retry other statuses, ignored ones, or with max_retries 0" do
    hits = [] of String
    with_node("bad", hits, 400) do |url|
      expect_raises(Elasticsearch::BadRequestError) { request(client_for([url]), "GET") }
    end
    with_node("busy", hits, 503) do |url|
      client_for([url]).perform_request("GET", "x", {:ignore => 503}).status.should eq(503)
      client_for([url]).perform_request("GET", "x", {:ignore => 503}) { fail "yielded" }.should be_nil
      expect_raises(Elasticsearch::ApiError) { request(client_for([url], {:max_retries => 0}), "GET") }
    end
    hits.size.should eq(4)
    client = client_for([down_url], {:max_retries => 0})
    expect_raises(Elasticsearch::ConnectionError) { request(client, "GET") }
    client.node_pool.nodes.first.failures.should eq(1)
  end

  it "takes :retry_on_status" do
    hits = [] of String
    with_node("a", hits, 500) do |url|
      client = Elasticsearch::Test::Client.new({:hosts => [url], :retry_on_status => [500]})
      expect_raises(Elasticsearch::ApiError) { request(client, "GET") }
      hits.size.should eq(4)
    end
  end

  it "does not retry a POST that was sent" do
    hits = [] of String
    with_node("busy", hits, 503) do |url|
      expect_raises(Elasticsearch::ApiError) { request(client_for([url]), "POST") }
      expect_raises(Elasticsearch::ApiError) { stream(client_for([url]), "POST") }
    end
    with_dropping_node(hits) do |url|
      expect_raises(Elasticsearch::ConnectionError) { request(client_for([url]), "POST") }
      expect_raises(Elasticsearch::ConnectionError) { stream(client_for([url]), "POST") }
      hits.should eq(["busy POST", "busy POST", "drop POST", "drop POST"])
      expect_raises(Elasticsearch::ConnectionError) { request(client_for([url]), "GET") }
      hits.size.should eq(8)
    end
  end

  it "retries a POST whose TLS handshake failed" do
    accepted = 0
    server = TCPServer.new("127.0.0.1", 0)
    spawn do
      while socket = server.accept?
        accepted += 1
        socket.close
      end
    end
    client = client_for(["https://127.0.0.1:#{server.local_address.port}"])
    expect_raises(Exception) { request(client, "POST") }
    accepted.should eq(4)
    server.close
  end

  it "retries timeouts only with :retry_on_timeout, and never a sent POST" do
    hits = [] of String
    with_node("slow", hits, delay: 200.milliseconds) do |url|
      params = {"request_timeout" => "0.02"}
      client = client_for([url])
      expect_raises(Elasticsearch::ConnectionTimeout) { client.perform_request("GET", "x", params) }
      hits.size.should eq(1)

      client = Elasticsearch::Test::Client.new({:hosts => [url], :retry_on_timeout => true, :max_retries => 1})
      expect_raises(Elasticsearch::ConnectionTimeout) { client.perform_request("GET", "x", params) }
      expect_raises(Elasticsearch::ConnectionTimeout) { client.perform_request("POST", "x", params) }
      sleep 50.milliseconds
      hits.should eq(["slow GET", "slow GET", "slow GET", "slow POST"])
    end
  end

  it "keeps the stale connection resend when retries are disabled" do
    server = TCPServer.new("127.0.0.1", 0)
    spawn do
      while socket = server.accept?
        HTTP::Request.from_io(socket)
        socket << "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"
        socket.close
      end
    end
    client = client_for(["http://127.0.0.1:#{server.local_address.port}"], {:max_retries => 0})
    2.times do
      request(client, "GET").status.should eq(200)
      sleep 20.milliseconds
    end
    server.close
  end

  it "never retries once the response was yielded" do
    hits = [] of String
    with_node("a", hits) do |url|
      calls = 0
      expect_raises(IO::Error, "disk full") do
        client_for([url]).perform_request("GET", "x") do
          calls += 1
          raise IO::Error.new("disk full")
        end
      end
      {calls, hits.size}.should eq({1, 1})
    end
  end

  it "calls the instrumentation hooks once, with the final outcome" do
    hits = [] of String
    with_node("bad", hits, 503) do |bad|
      with_node("good", hits) do |good|
        hook = RecordingHook.new
        client = Elasticsearch::Test::Client.new({:hosts => [bad, good], :instrumentation => hook})
        request(start_at_first(client), "GET")
        stream(start_at_first(client))
        hook.before.should eq(2)
        hook.outcomes.should eq([{200, false}, {200, false}])
      end
    end
  end

  it "rejects invalid settings" do
    url = "http://localhost:9200"
    [-1, "many", true].each do |value|
      expect_raises(ArgumentError, ":max_retries") { Elasticsearch::Test::Client.new({:url => url, :max_retries => value}) }
    end
    [[200], [600], ["503"], 503].each do |value|
      expect_raises(ArgumentError, ":retry_on_status") { Elasticsearch::Test::Client.new({:url => url, :retry_on_status => value}) }
    end
    expect_raises(ArgumentError, ":retry_on_timeout") { Elasticsearch::Test::Client.new({:url => url, :retry_on_timeout => "yes"}) }
    config = Elasticsearch::Test::Client.new({:url => url}).config
    {config.max_retries, config.retry_on_status, config.retry_on_timeout?}.should eq({3, [429, 502, 503, 504], false})
  end
end
