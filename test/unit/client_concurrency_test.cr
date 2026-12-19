require "../spec_helper_base"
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
  it "builds namespace clients eagerly in initialize" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    # Read the instance variables before any accessor could memoize them.
    client.@cat.should_not be_nil
    client.@cluster.should_not be_nil
    client.@indices.should_not be_nil
    client.@ingest.should_not be_nil
    client.@nodes.should_not be_nil
    client.@snapshot.should_not be_nil
    client.@tasks.should_not be_nil
    client.cat.should be(client.cat)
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
  end

  it "returns a copy from #settings, so mutating it changes neither the client nor its namespaces" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    client.settings[:host] = "mutated"
    client.settings[:host].should eq("localhost")
    client.cat.@settings[:host].should eq("localhost")
    client.settings.same?(client.settings).should be_false
  end

  it "deep-copies the :headers setting, so neither the caller nor #settings can change what is sent" do
    headers = {"X-A" => "1"}
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :headers => headers})
    headers["X-Caller"] = "late"
    client.settings[:headers].as(Hash(String, String))["X-Getter"] = "late"
    [client.build_headers, client.cat.build_headers].each do |built|
      built["X-A"].should eq("1")
      built["X-Caller"]?.should be_nil
      built["X-Getter"]?.should be_nil
    end
  end

  it "serves concurrent requests from many fibers sharing one client" do
    with_stub_server do |port|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      n = 20
      done = Channel(Bool).new(n)
      n.times do
        spawn do
          done.send client.cat.indices.as(JSON::Any)["ok"].as_bool
        end
      end
      n.times { done.receive.should be_true }
    end
  end

  {% if flag?(:execution_context) && flag?(:preview_mt) %}
    it "serves concurrent requests from a Fiber::ExecutionContext::Parallel" do
      with_stub_server do |port|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
        n = 20
        context = Fiber::ExecutionContext::Parallel.new("es-spec", 4)
        done = Channel(Bool).new(n)
        n.times do
          context.spawn do
            done.send client.cat.indices.as(JSON::Any)["ok"].as_bool
          end
        end
        n.times { done.receive.should be_true }
      end
    end
  {% end %}
end
