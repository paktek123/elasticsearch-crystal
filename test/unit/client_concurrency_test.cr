require "../spec_helper"
require "http/server"

# Unit specs: no Elasticsearch needed. A local HTTP::Server on an ephemeral
# port stands in for the cluster (the transport is HTTP::Client).
private def with_stub_server(&)
  server = HTTP::Server.new do |context|
    context.response.content_type = "application/json"
    context.response.print %({"ok":true})
  end
  address = server.bind_tcp "127.0.0.1", 0
  spawn { server.listen }
  Fiber.yield
  begin
    yield address.port
  ensure
    server.close
  end
end

describe "Elasticsearch::API::Client sharing" do
  it "builds namespace clients eagerly and returns the same instance" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    client.cat.should be(client.cat)
    client.cluster.should be(client.cluster)
    client.indices.should be(client.indices)
    client.ingest.should be(client.ingest)
    client.nodes.should be(client.nodes)
    client.snapshot.should be(client.snapshot)
    client.tasks.should be(client.tasks)
  end

  it "copies settings so later mutation of the caller's hash has no effect" do
    settings = {:host => "localhost", :port => 9200} of Symbol => String | Int32
    client = Elasticsearch::API::Client.new(settings)
    settings[:host] = "elsewhere"
    settings[:port] = 1
    client.settings[:host].should eq("localhost")
    client.settings[:port].should eq(9200)
    client.cat.@settings[:host].should eq("localhost")
    client.settings.should_not be(settings)
  end

  it "serves concurrent requests from many fibers sharing one client" do
    with_stub_server do |port|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      n = 20
      done = Channel(Int32).new(n)
      n.times do
        spawn do
          done.send client.cat.indices.to_s.includes?("ok") ? 200 : 500
        end
      end
      n.times { done.receive.should eq(200) }
    end
  end

  {% if flag?(:execution_context) && flag?(:preview_mt) %}
    it "serves concurrent requests from a Fiber::ExecutionContext::Parallel" do
      with_stub_server do |port|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
        n = 20
        context = Fiber::ExecutionContext::Parallel.new("es-spec", 4)
        done = Channel(Int32).new(n)
        n.times do
          context.spawn do
            done.send client.cat.indices.to_s.includes?("ok") ? 200 : 500
          end
        end
        n.times { done.receive.should eq(200) }
      end
    end
  {% end %}
end
