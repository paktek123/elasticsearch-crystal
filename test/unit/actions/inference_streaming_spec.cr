require "../../spec_helper_base"
require "http/server"

# Runs against a local HTTP::Server, no Elasticsearch needed.
private record Seen, method : String, resource : String, headers : HTTP::Headers, body : String?

private def with_server(handler : HTTP::Server::Response ->, settings = {} of Symbol => Int32, &)
  requests = [] of Seen
  peers = [] of String
  server = HTTP::Server.new do |ctx|
    request = ctx.request
    requests << Seen.new(request.method, request.resource, request.headers.dup, request.body.try(&.gets_to_end))
    peers << request.remote_address.to_s
    ctx.response.content_type = "text/event-stream"
    handler.call(ctx.response)
  end
  address = server.bind_tcp("127.0.0.1", 0)
  spawn { server.listen }
  Fiber.yield
  client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => address.port, :pool_size => 1}.merge(settings))
  begin
    yield client, requests, peers
  ensure
    client.close
    server.close
  end
end

private def send(response, text : String)
  response.print text
  response.flush
end

private def message(data : String, type = "message")
  "\uFEFFevent: #{type}\ndata: #{data}\n\n"
end

private DONE = ->(response : HTTP::Server::Response) do
  send(response, message(%({"n":1})))
  send(response, message("[DONE]"))
end

describe "Streaming inference" do
  it "requests the completion stream" do
    with_server(DONE) do |client, requests, peers|
      events = [] of JSON::Any
      2.times do
        client.inference.stream_completion({:inference_id => "a/b?c", :timeout => "5s", :body => {"input" => "hi"}}) do |event|
          events << event
        end
      end
      events.map(&.["n"].as_i).should eq [1, 1]
      request = requests.first
      request.method.should eq "POST"
      request.resource.should eq "/_inference/completion/a%2Fb%3Fc/_stream?timeout=5s"
      request.headers["Accept"].should eq "text/event-stream"
      request.headers["Content-Type"].should eq "application/json"
      request.body.should eq %({"input":"hi"})
      peers.uniq.size.should eq 1 # the stream was read to the end
    end
  end

  it "requests the chat completion stream under both names" do
    with_server(DONE, {:compatibility_version => 8, :verify_product => 0}) do |client, requests, _|
      arguments = {:inference_id => "my-id", :body => {"messages" => [] of String}}
      count = 0
      client.inference.chat_completion_unified(arguments) { count += 1 }
      client.inference.chat_completion_streaming(arguments) { count += 1 }
      count.should eq 2
      requests.map(&.resource).uniq.should eq ["/_inference/chat_completion/my-id/_stream"]
      requests.first.headers["Accept"].should eq "text/event-stream"
      requests.first.headers["Content-Type"].should eq "application/json"
    end
  end

  it "yields events as they arrive, also when a chunk ends mid-line" do
    received = Channel(Nil).new
    handler = ->(response : HTTP::Server::Response) do
      send(response, "data: {\"n\"")
      sleep 10.milliseconds
      send(response, ":1}\n\n")
      select
      when received.receive
      when timeout(3.seconds)
        raise "the first event was not yielded before the stream ended"
      end
      send(response, "data: {\"n\":2}\n\n")
    end
    with_server(handler) do |client, _, _|
      numbers = [] of Int32
      client.inference.stream_completion({:inference_id => "my-id", :body => {"input" => "hi"}}) do |event|
        numbers << event["n"].as_i
        received.send(nil) if numbers.size == 1
      end
      numbers.should eq [1, 2]
    end
  end

  it "raises the typed error for an error event" do
    handler = ->(response : HTTP::Server::Response) do
      send(response, message(%({"n":1})))
      send(response, message(%({"error":{"type":"status_exception","reason":"quota"},"status":400}), "error"))
    end
    with_server(handler) do |client, _, _|
      events = 0
      error = expect_raises(Elasticsearch::BadRequestError, "quota") do
        client.inference.stream_completion({:inference_id => "my-id", :body => {"input" => "hi"}}) { events += 1 }
      end
      error.error_type.should eq "status_exception"
      events.should eq 1
    end
  end

  it "raises on an HTTP error without calling the block" do
    handler = ->(response : HTTP::Server::Response) do
      response.status_code = 404
      response.content_type = "application/json"
      response.print %({"error":{"type":"resource_not_found_exception","reason":"none"},"status":404})
    end
    with_server(handler) do |client, _, _|
      expect_raises(Elasticsearch::NotFoundError) do
        client.inference.chat_completion_unified({:inference_id => "my-id", :body => {"messages" => [] of String}}) do
          fail "block called"
        end
      end
    end
  end

  it "takes type and reason from an SSE-framed HTTP error" do
    handler = ->(response : HTTP::Server::Response) do
      response.status_code = 404
      send(response, message(%({"error":{"type":"resource_not_found_exception","reason":"none"},"status":404}), "error"))
    end
    with_server(handler) do |client, _, _|
      error = expect_raises(Elasticsearch::NotFoundError, "none") do
        client.inference.stream_completion({:inference_id => "my-id", :body => {"input" => "hi"}}) { fail "block called" }
      end
      error.error_type.should eq "resource_not_found_exception"
      error.reason.should eq "none"
    end
  end

  it "takes the message and status of a chat completion error event" do
    data = %({"error":{"code":"too_many_requests","message":"Rate limit reached","type":"rate_limit_error"}})
    handler = ->(response : HTTP::Server::Response) { send(response, message(data, "error")) }
    with_server(handler) do |client, _, _|
      error = expect_raises(Elasticsearch::ApiError, "Rate limit reached") do
        client.inference.chat_completion_streaming({:inference_id => "my-id", :body => {"messages" => [] of String}}) { }
      end
      error.status.should eq 429
      error.reason.should eq "Rate limit reached"
      error.error_type.should eq "rate_limit_error"
    end
  end

  it "checks the required arguments" do
    client = Elasticsearch::Test::Client.new({:host => "127.0.0.1", :port => 1})
    expect_raises(ArgumentError, "inference_id") { client.inference.stream_completion({:body => {"input" => "a"}}) { } }
    expect_raises(ArgumentError, "body") { client.inference.stream_completion({:inference_id => "a"}) { } }
    expect_raises(ArgumentError, "inference_id") { client.inference.chat_completion_unified({:body => {"a" => "b"}}) { } }
    expect_raises(ArgumentError, "body") { client.inference.chat_completion_streaming({:inference_id => "a"}) { } }
  end
end
