require "../../src/elasticsearch/api"
require "spec"
require "log/spec"
require "http/server"

private class Recording < Elasticsearch::Instrumentation
  getter before = [] of {String?, Int32?}
  getter events = [] of Elasticsearch::RequestEvent

  def before_request(event : Elasticsearch::RequestEvent) : Nil
    @before << {event.endpoint_name, event.status}
  end

  def after_request(event : Elasticsearch::RequestEvent) : Nil
    @events << event
  end
end

private class Failing < Elasticsearch::Instrumentation
  def after_request(event : Elasticsearch::RequestEvent) : Nil
    raise "hook bug"
  end
end

# Yields a client of a local server that answers every request with `status`.
private def with_client(hook : Elasticsearch::Instrumentation, status = 200, &)
  server = HTTP::Server.new do |context|
    context.request.body.try(&.gets_to_end)
    context.response.status_code = status
    context.response.content_type = "application/json"
    context.response.print %({"reply":"pong","items":[]})
  end
  port = server.bind_tcp("127.0.0.1", 0).port
  spawn { server.listen }
  Fiber.yield # let the server start before it can be closed
  client = Elasticsearch::API::Client.new({:scheme => "http", :host => "127.0.0.1", :port => port, :instrumentation => hook,
                                           :api_key => "c2VjcmV0", :allow_insecure_auth => true})
  begin
    yield client
  ensure
    client.close
    server.close
  end
end

describe "observability" do
  it "logs method, path, status and duration without the query string or credentials" do
    with_client(Recording.new) do |client|
      Log.capture("elasticsearch") do |logs|
        client.search({:index => "i", :q => "private", :body => {"query" => "ping"}})
        logs.check(:trace, /^request body: .*ping/)
        logs.next(:trace, /^response body: .*pong/)
        logs.next(:debug, /^GET \/i\/_search 200 \d+\.\dms$/)
        logs.empty
      end
    end
  end

  it "redacts bodies of APIs that carry credentials" do
    with_client(Recording.new) do |client|
      Log.capture("elasticsearch") do |logs|
        client.security.put_user({:username => "u", :body => {"password" => "hunter2"}})
        logs.check(:trace, "request body: [REDACTED]")
        logs.next(:trace, "response body: [REDACTED]")
      end
    end
  end

  it "calls the hooks with the API name of the action" do
    hook = Recording.new
    with_client(hook) do |client|
      client.search({:index => "i"})
      client.index({:index => "i", :type => "_doc", :id => nil, :body => {"a" => 1}})
      client.create({:index => "i", :type => "_doc", :id => "1", :body => {"a" => 1}})
      client.indices.create({:index => "i"})
      client.inference.completion({:inference_id => "m", :body => {"input" => "x"}})
      action = Elasticsearch::Helpers::BulkAction.new("index", source: {"a" => 1})
      Elasticsearch::Helpers::BulkIndexer.new(client, "i", raise_on_error: false).run([action])
      client.perform_request("GET", "_cat/health")
      client.with_options(opaque_id: "x").indices.refresh({:index => "i"})
    end
    hook.events.map(&.endpoint_name).should eq ["search", "index", "create", "indices.create",
                                                "inference.completion", "bulk", nil, "indices.refresh"]
    hook.before.first.should eq({"search", nil})
    event = hook.events.first
    {event.method, event.path, event.status, event.error}.should eq({"GET", "/i/_search", 200, nil})
    event.duration.should_not be_nil
  end

  it "reports error statuses, also from the streaming form" do
    hook = Recording.new
    with_client(hook, status: 404) do |client|
      expect_raises(Elasticsearch::NotFoundError) { client.indices.get({:index => "i"}) }
      expect_raises(Elasticsearch::NotFoundError) { client.perform_request("GET", "i") { } }
    end
    hook.events.map(&.status).should eq [404, 404]
    hook.events.each(&.error.should(be_a(Elasticsearch::NotFoundError)))
  end

  it "reports connection errors without a status" do
    hook = Recording.new
    server = TCPServer.new("127.0.0.1", 0)
    port = server.local_address.port
    server.close
    client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :instrumentation => hook})
    Log.capture("elasticsearch") do |logs|
      expect_raises(Elasticsearch::ConnectionError) { client.info }
      logs.check(:debug, /^GET \/ Elasticsearch::ConnectionError /)
    end
    hook.events.first.status.should be_nil
    hook.events.first.error.should be_a(Elasticsearch::ConnectionError)
  end

  it "does not fail the request when a hook raises" do
    with_client(Failing.new) do |client|
      Log.capture("elasticsearch") do |logs|
        client.info
        logs.check(:warn, "Instrumentation hook failed: Exception")
      end
    end
  end

  it "shows only the class of the hook when the client is inspected" do
    with_client(Recording.new) do |client|
      client.inspect.should contain %(:instrumentation => "Recording")
    end
  end
end
