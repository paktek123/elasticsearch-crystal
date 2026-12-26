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

private class FailingBefore < Elasticsearch::Instrumentation
  def before_request(event : Elasticsearch::RequestEvent) : Nil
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

  it "redacts bodies of the connector, Logstash and ES|QL data source APIs" do
    with_client(Recording.new) do |client|
      {"_connector/x/_configuration", "_logstash/pipeline/p", "_query/data_source/d"}.each do |path|
        Log.capture("elasticsearch") do |logs|
          client.perform_request("PUT", path, {} of String => String, {"values" => {"password" => "hunter2"}})
          logs.check(:trace, "request body: [REDACTED]")
          logs.next(:trace, "response body: [REDACTED]")
        end
      end
    end
  end

  it "logs only the size of a body that is not valid UTF-8" do
    with_client(Recording.new) do |client|
      Log.capture("elasticsearch") do |logs|
        client.perform_request("POST", "i/_bulk", {} of String => String, String.new(Bytes[0xff, 0xfe]), ndjson: true)
        logs.check(:trace, "request body: [2 bytes]")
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

  it "reports the API name of actions that share a request helper" do
    hook = Recording.new
    names = [] of String
    with_client(hook) do |client|
      {% for name in %w(update_active_filtering update_api_key_id update_configuration update_error update_features
                       update_filtering update_filtering_validation update_index_name update_name update_native
                       update_pipeline update_scheduling update_service_type update_status) %}
        client.connector.{{name.id}}({:connector_id => "c", :body => {"a" => 1}})
        names << "connector." + {{name}}
      {% end %}
    end
    hook.events.map(&.endpoint_name).should eq names
  end

  it "does not report a HEAD 404 as an error" do
    hook = Recording.new
    with_client(hook, status: 404) do |client|
      client.indices.exists({:index => "i"}).should be_false
      expect_raises(Elasticsearch::NotFoundError) { client.perform_request("HEAD", "i") { } }
    end
    hook.events.map { |e| {e.method, e.status, e.error} }.should eq [{"HEAD", 404, nil}, {"HEAD", 404, nil}]
  end

  it "reports an ignored status without an error" do
    hook = Recording.new
    with_client(hook, status: 404) do |client|
      client.perform_request("GET", "i", {"ignore" => "404"})
    end
    hook.events.map { |e| {e.status, e.error} }.should eq [{404, nil}]
  end

  it "reports a successful streamed request without logging its response body" do
    hook = Recording.new
    with_client(hook) do |client|
      Log.capture("elasticsearch") do |logs|
        client.perform_request("GET", "i/_search") { |response| response.body_io.gets_to_end }
        logs.check(:debug, /^GET \/i\/_search 200 /)
        logs.empty
      end
    end
    hook.events.map { |e| {e.status, e.error} }.should eq [{200, nil}]
  end

  it "rejects an :instrumentation setting that is not an Instrumentation" do
    expect_raises(ArgumentError, ":instrumentation must be an Elasticsearch::Instrumentation, got String") do
      Elasticsearch::API::Client.new({:instrumentation => "nope"})
    end
  end

  it "does not fail the request when a hook raises" do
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
    { {Failing.new, "after_request"}, {FailingBefore.new, "before_request"} }.each do |hook, name|
      with_client(hook) do |client|
        Log.capture("elasticsearch") do |logs|
          client.info
          logs.check(:warn, "Instrumentation hook failed: #{hook.class}##{name} raised Exception")
        end
      end
    end
  end

  it "shows only the class of the hook when the client is inspected" do
    with_client(Recording.new) do |client|
      client.inspect.should contain %(:instrumentation => "Recording")
    end
  end
end
