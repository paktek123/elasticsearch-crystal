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

# Fails, rather than hangs, when a request never returns.
private def receive_in_time(done : Channel(Bool)) : Bool
  select
  when ok = done.receive
    ok
  when timeout(10.seconds)
    raise "request did not finish within 10 seconds"
  end
end

describe "Elasticsearch::API::Client sharing" do
  it "builds all namespace clients eagerly in initialize" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    # Read the instance variables before any accessor could memoize them.
    client.@async_search.should_not be_nil
    client.@cat.should_not be_nil
    client.@cluster.should_not be_nil
    client.@encryption.should_not be_nil
    client.@eql.should_not be_nil
    client.@esql.should_not be_nil
    client.@features.should_not be_nil
    client.@ilm.should_not be_nil
    client.@indices.should_not be_nil
    client.@inference.should_not be_nil
    client.@ingest.should_not be_nil
    client.@license.should_not be_nil
    client.@migration.should_not be_nil
    client.@nodes.should_not be_nil
    client.@security.should_not be_nil
    client.@snapshot.should_not be_nil
    client.@sql.should_not be_nil
    client.@tasks.should_not be_nil
    client.@xpack.should_not be_nil
    client.cat.should be(client.cat)
    client.security.should be(client.security)
  end

  it "copies settings so later mutation of the caller's hash has no effect" do
    settings = {:host => "localhost", :port => 9200} of Symbol => String | Int32
    client = Elasticsearch::API::Client.new(settings)
    settings[:host] = "elsewhere"
    settings[:port] = 1
    client.settings[:host].should eq("localhost")
    client.settings[:port].should eq("9200")
    client.cat.@settings[:host].should eq("localhost")
  end

  it "returns a redacted copy from #settings, so mutating it changes neither the client nor its namespaces" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key => "secret-key"})
    client.settings[:api_key].should_not contain("secret-key")
    client.settings[:host] = "mutated"
    client.settings[:host].should eq("localhost")
    client.cat.@settings[:host].should eq("localhost")
  end

  it "deep-copies the :headers setting, so the caller's hash cannot change what is sent" do
    headers = {"X-A" => "1"}
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :headers => headers})
    headers["X-Caller"] = "late"
    [client.build_headers, client.cat.build_headers].each do |built|
      built["X-A"].should eq("1")
      built["X-Caller"]?.should be_nil
    end
  end

  it "gives namespace clients the same credentials as the root client" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200, :api_key => "abc", :allow_insecure_auth => true})
    client.security.build_headers["Authorization"].should eq(client.build_headers["Authorization"])
    client.build_headers["Authorization"].should eq("ApiKey abc")
  end

  it "closes every namespace client, including indices whose own #close is the close-index API" do
    client = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    client.close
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
        n.times { receive_in_time(done).should be_true }
      end
    end

    it "uses one pool when parallel fibers make a fresh client's first requests" do
      with_stub_server do |port|
        context = Fiber::ExecutionContext::Parallel.new("es-first", 4)
        n = 20
        100.times do
          client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :pool_size => 2})
          done = Channel(Bool).new(n)
          pools = Channel(Elasticsearch::Transport::Pool).new(n)
          ready = Atomic(Int32).new(0)
          n.times do
            context.spawn do
              # Hold each thread's first fiber until all 4 threads are running, so they race.
              ready.add(1)
              deadline = Time.utc + 100.milliseconds
              while ready.get < 4 && Time.utc < deadline
              end
              pools.send client.cat.pool
              done.send client.cat.indices.as(JSON::Any)["ok"].as_bool
            end
          end
          first = pools.receive
          (n - 1).times { pools.receive.should be(first) }
          n.times { receive_in_time(done).should be_true }
          client.close
        end
      end
    end
  {% end %}
end
