require "../spec_helper_base"
require "http/server"

private class ListProvider < Elasticsearch::TokenProvider
  property? failing = false
  getter calls = 0

  def token : String
    raise IO::Error.new("identity provider unavailable") if failing?
    "token-#{@calls += 1}"
  end
end

private def node_json(address : String, roles = ["data", "master"])
  {"roles" => roles, "http" => {"publish_address" => address}}
end

# A stub node answering sniffs with whatever `nodes` returns; `seen` records
# "path authorization" of every request.
private def with_stub(nodes : -> Array(String), status = 200, seen = [] of String, &)
  server = HTTP::Server.new do |ctx|
    seen << "#{ctx.request.path} #{ctx.request.headers["Authorization"]?}"
    ctx.response.content_type = "application/json"
    ctx.response.status_code = status
    infos = nodes.call.map_with_index { |address, i| {"n#{i}", node_json(address)} }.to_h
    ctx.response.print({"nodes" => infos}.to_json)
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  begin
    yield address.port
  ensure
    server.close
  end
end

private def client_for(port : Int32, settings)
  Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => port}.merge(settings))
end

private def ports(client)
  client.node_pool.nodes.map(&.pool.port)
end

private def eventually(&)
  200.times do
    return if yield
    sleep 10.milliseconds
  end
  fail "condition not met in time"
end

describe Elasticsearch::Transport::Sniffer do
  it "parses publish addresses and skips dedicated masters" do
    body = {"nodes" => {
      "a" => node_json("10.0.0.1:9200"),
      "b" => node_json("es2.local/10.0.0.2:9201", ["data"]),
      "c" => node_json("[::1]:9202"),
      "d" => node_json("es4/[::1]:9203", [] of String),
      "e" => node_json("10.0.0.5:9200", ["master"]),
      "f" => {"roles" => ["data"]},
      "g" => node_json("nonsense"),
      "h" => node_json("user@evil:9200"),
      "i" => node_json("bad host/10.0.0.6:9200"),
      "j" => node_json("es\r\nX: y/10.0.0.7:9200"),
    }}.to_json
    Elasticsearch::Transport::Sniffer.parse(body).should eq(
      [{"10.0.0.1", 9200}, {"es2.local", 9201}, {"::1", 9202}, {"es4", 9203}])
  end

  it "replaces the nodes before the first request, with the client's credentials" do
    seen = [] of String
    target = 0
    with_stub(-> { ["127.0.0.1:#{target}"] }, seen: seen) do |port|
      target = port
      client = client_for(port, {:sniff_on_start => true, :api_key => "k", :scheme => "http", :allow_insecure_auth => true})
      client.perform_request("GET", "_search")
      seen.should eq(["/_nodes/_all/http ApiKey k", "/_search ApiKey k"])
      client.close
    end
  end

  it "sniffs with basic auth" do
    seen = [] of String
    target = 0
    with_stub(-> { ["127.0.0.1:#{target}"] }, seen: seen) do |port|
      target = port
      client = client_for(port, {:sniff_on_start => true, :user => "u", :password => "p", :scheme => "http", :allow_insecure_auth => true})
      client.perform_request("GET", "_search")
      basic = "Basic #{Base64.strict_encode("u:p")}"
      seen.should eq(["/_nodes/_all/http #{basic}", "/_search #{basic}"])
      client.close
    end
  end

  it "asks the token provider for each sniff, and keeps the nodes when it fails" do
    seen = [] of String
    addresses = [] of String
    with_stub(-> { addresses }, seen: seen) do |port|
      addresses << "127.0.0.1:#{port}"
      provider = ListProvider.new
      client = client_for(port, {:sniff_on_start => true, :sniff_on_node_failure => true, :min_delay_between_sniffing => 0,
                                 :token_provider => provider, :scheme => "http", :allow_insecure_auth => true})
      node = client.node_pool.nodes.first
      seen.should eq(["/_nodes/_all/http Bearer token-1"])

      client.node_pool.mark_dead(node)
      eventually { seen.size == 2 }
      seen.last.should eq("/_nodes/_all/http Bearer token-2")

      provider.failing = true
      addresses << "127.0.0.1:1"
      client.node_pool.mark_dead(node)
      sleep 50.milliseconds
      seen.size.should eq(2)
      ports(client).should eq([port])
      client.close
    end
  end

  it "asks the seed again when no reported node answers, and keeps it" do
    with_stub(-> { ["127.0.0.1:1"] }) do |port|
      client = client_for(port, {:sniff_on_start => true, :sniff_on_node_failure => true, :min_delay_between_sniffing => 0})
      ports(client).should eq([1])
      client.node_pool.mark_dead(client.node_pool.nodes.first)
      eventually { ports(client) == [1, port] }
      client.close
    end
  end

  it "keeps the node of an address still present and rate-limits sniffs" do
    addresses = [] of String
    seen = [] of String
    with_stub(-> { addresses }, seen: seen) do |port|
      addresses << "127.0.0.1:#{port}"
      client = client_for(port, {:sniff_on_start => true, :sniff_on_node_failure => true})
      now = Time::Span.zero
      seed = client.node_pool.nodes.first
      client.node_pool.clock = -> { now }
      client.node_pool.nodes.first.should be(seed)

      addresses << "127.0.0.1:1"
      client.node_pool.mark_dead(seed) # within min_delay of the start sniff
      sleep 50.milliseconds
      seen.size.should eq(1)

      now = 1.minute
      client.node_pool.mark_dead(seed)
      eventually { ports(client) == [port, 1] }
      client.node_pool.nodes.first.should be(seed)
      seed.failures.should eq(2)
      client.close
    end
  end

  it "keeps the current nodes when the sniff is empty or refused" do
    [200, 401].each do |status|
      with_stub(-> { [] of String }, status: status) do |port|
        client = client_for(port, {:sniff_on_start => true})
        ports(client).should eq([port])
        client.close
      end
    end
  end

  it "sniffs on an interval until closed" do
    addresses = [] of String
    seen = [] of String
    with_stub(-> { addresses }, seen: seen) do |port|
      addresses << "127.0.0.1:#{port}"
      client = client_for(port, {:sniff_interval => "0.02", :min_delay_between_sniffing => 0})
      client.node_pool
      eventually { seen.size >= 2 }
      client.close
      sleep 50.milliseconds
      count = seen.size
      sleep 100.milliseconds
      seen.size.should eq(count)
    end
  end

  it "lets a request finish on the pool of a removed node, then closes its connection" do
    pool = Elasticsearch::Transport::Pool.new("127.0.0.1", 1, 1)
    nodes = Elasticsearch::Transport::NodePool.new([pool])
    lease = pool.checkout
    nodes.replace([{"127.0.0.1", 2}], ->(host : String, port : Int32) { Elasticsearch::Transport::Pool.new(host, port) })
    nodes.nodes.map(&.pool.port).should eq([2])
    pool.checkin(lease)
    again = pool.checkout # not closed, and the returned connection was dropped
    again.fresh.should be_true
    pool.discard(again)
  end

  it "is rejected with a Cloud ID or in serverless mode" do
    cloud_id = "name:#{Base64.strict_encode("example.com$uuid$kibana")}"
    [{:cloud_id => cloud_id, :sniff_on_start => true},
     {:server_mode => :serverless, :sniff_interval => 60}].each do |settings|
      expect_raises(ArgumentError, "Sniffing cannot be used") { Elasticsearch::API::Client.new(settings) }
    end
  end

  it "rejects invalid settings" do
    [{:sniff_on_start => "yes"}, {:sniff_interval => 0}, {:sniff_timeout => "x"}].each do |settings|
      expect_raises(ArgumentError) { Elasticsearch::API::Client.new(settings) }
    end
  end
end
