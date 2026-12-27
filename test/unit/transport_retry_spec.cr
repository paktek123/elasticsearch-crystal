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

# A node with keep-alive connections. `drop` makes it read each request and hang up,
# `close_idle` closes the connections opened so far, as a server does after a timeout.
private class WarmNode
  getter hits = 0
  property? drop = false

  def initialize
    @server = TCPServer.new("127.0.0.1", 0)
    @sockets = [] of TCPSocket
    spawn do
      while socket = @server.accept?
        @sockets << socket
        spawn serve(socket)
      end
    end
  end

  def url : String
    "http://127.0.0.1:#{@server.local_address.port}"
  end

  # Opens `count` pooled connections.
  def warm(client, count = 4) : Nil
    done = Channel(Nil).new
    count.times do
      spawn do
        client.perform_request("GET", "warm")
        done.send(nil)
      end
    end
    count.times { done.receive }
    @sockets.size.should eq(count)
  end

  def close_idle : Nil
    @sockets.each(&.close)
    sleep 20.milliseconds
  end

  def close : Nil
    @server.close
    @sockets.each(&.close)
  end

  private def serve(socket) : Nil
    while request = HTTP::Request.from_io(socket).as?(HTTP::Request)
      request.body.try &.gets_to_end
      if drop?
        @hits += 1
        break
      end
      # long enough for concurrent requests to need a connection each
      sleep 20.milliseconds
      socket << "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nok"
      socket.flush
    end
    socket.close
  rescue IO::Error
  end
end

private def with_warm_node(&)
  node = WarmNode.new
  begin
    yield node
  ensure
    node.close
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

  # 1.7 to 1.20 also resend inside the stdlib, see Connection::LIMIT_RESEND
  {% if Elasticsearch::Transport::Connection::LIMIT_RESEND %}
    it "resends once per call, however many warm connections there are" do
      [{0, 2}, {3, 5}].each do |(max_retries, sends)|
        [false, true].each do |streaming|
          with_warm_node do |node|
            client = client_for([node.url], {:max_retries => max_retries})
            node.warm(client)
            node.drop = true
            expect_raises(Elasticsearch::ConnectionError) do
              streaming ? stream(client) : request(client, "GET")
            end
            node.hits.should eq(sends)
            client.close
          end
        end
      end
    end

    it "resends once per call through a proxy too" do
      [false, true].each do |streaming|
        # a warm node stands in for the proxy
        with_warm_node do |proxy|
          client = Elasticsearch::Test::Client.new({:hosts => ["http://elasticsearch.test:9200"], :proxy => proxy.url})
          proxy.warm(client)
          proxy.drop = true
          expect_raises(Elasticsearch::ConnectionError) do
            streaming ? stream(client) : request(client, "GET")
          end
          proxy.hits.should eq(5)
          client.close
        end
      end
    end
  {% end %}

  it "does not resend a request with retry: false through a proxy" do
    with_warm_node do |proxy|
      client = Elasticsearch::Test::Client.new({:hosts => ["http://elasticsearch.test:9200"], :proxy => proxy.url})
      proxy.warm(client)
      proxy.drop = true
      expect_raises(Elasticsearch::ConnectionError) { client.perform_request("GET", "x", retry: false) }
      proxy.hits.should eq(1)
      expect_raises(Elasticsearch::ConnectionError) { client.perform_request("GET", "x", retry: false) { } }
      proxy.hits.should eq(2)
      client.close
    end
  end

  it "resends on a new connection when all warm ones were closed while idle" do
    [false, true].each do |streaming|
      with_warm_node do |node|
        client = client_for([node.url], {:max_retries => 0})
        node.warm(client)
        node.close_idle
        streaming ? stream(client).should(eq("ok")) : request(client, "GET").status.should(eq(200))
        client.close
      end
    end
  end

  it "treats a request with retry: false like a POST" do
    hits = [] of String
    with_node("busy", hits, 503) do |url|
      client = client_for([url])
      expect_raises(Elasticsearch::ApiError) { client.perform_request("PUT", "x", retry: false) }
      expect_raises(Elasticsearch::ApiError) { client.perform_request("PUT", "x", retry: false) { } }
      hits.size.should eq(2)
    end

    # never sent, so still retried
    hits.clear
    with_node("up", hits) do |up|
      client = start_at_first(client_for([down_url, up]))
      client.perform_request("PUT", "x", retry: false).status.should eq(200)
      start_at_first(client).perform_request("PUT", "x", retry: false) { }
      hits.size.should eq(2)
    end

    # sent on a reused connection: not resent by the pool or the stdlib
    [nil, "5"].each do |timeout|
      with_warm_node do |node|
        client = client_for([node.url])
        node.warm(client)
        node.drop = true
        params = timeout ? {"request_timeout" => timeout} : {} of String => String
        expect_raises(Elasticsearch::ConnectionError) { client.perform_request("PUT", "x", params, retry: false) }
        expect_raises(Elasticsearch::ConnectionError) { client.perform_request("PUT", "x", params, retry: false) { } }
        node.hits.should eq(2)
        client.close
      end
    end
  end

  it "sends actions that trigger work only once" do
    hits = [] of String
    with_node("busy", hits, 503) do |url|
      client = client_for([url])
      expect_raises(Elasticsearch::ApiError) { client.watcher.execute_watch({:id => "w"}) }
      expect_raises(Elasticsearch::ApiError) { client.slm.execute_lifecycle({:policy_id => "p"}) }
      expect_raises(Elasticsearch::ApiError) { client.enrich.execute_policy({:name => "p"}) }
      expect_raises(Elasticsearch::ApiError) do
        client.security.create_service_token({:namespace => "n", :service => "s", :name => "t"})
      end
      hits.should eq(["busy PUT"] * 4)
    end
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

  it "has no delay between retries unless both backoff settings are above 0" do
    [{} of Symbol => Int32, {:retry_backoff_base => 1}, {:retry_backoff_cap => 1},
     {:retry_backoff_base => 1, :retry_backoff_cap => 0}].each do |settings|
      client_for([down_url], settings).config.retry_delay(1).should be_nil
    end
  end

  it "picks a random delay up to min(cap, base * 2 ** (n - 1))" do
    config = Elasticsearch::Test::Client.new({:retry_backoff_base => "0.5", :retry_backoff_cap => 3}).config
    random = Random.new(1)
    {1 => 0.5, 2 => 1.0, 3 => 2.0, 4 => 3.0, 5000 => 3.0}.each do |retry, limit|
      delays = Array.new(200) { config.retry_delay(retry, random).not_nil!.total_seconds }
      delays.min.should be >= 0
      delays.max.should be <= limit
      delays.max.should be > limit * 0.9
    end
  end

  it "retries after a delay, in both forms" do
    hits = [] of String
    with_node("a", hits, status: 503) do |url|
      client = Elasticsearch::Test::Client.new({:hosts => [url], :max_retries => 1, :retry_backoff_base => 0.001, :retry_backoff_cap => 0.001})
      expect_raises(Elasticsearch::ApiError) { client.perform_request("GET", "a") }
      expect_raises(Elasticsearch::ApiError) { client.perform_request("GET", "b") { } }
    end
    hits.size.should eq(4)
  end

  it "rejects invalid backoff settings" do
    [:retry_backoff_base, :retry_backoff_cap].each do |key|
      [-1, "soon", "Infinity", false].each do |value|
        expect_raises(ArgumentError, key.to_s) { Elasticsearch::Test::Client.new({key => value}) }
      end
    end
    expect_raises(ArgumentError, "retry_backoff_cap") do
      Elasticsearch::Test::Client.new({:retry_backoff_base => 2, :retry_backoff_cap => 1})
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
