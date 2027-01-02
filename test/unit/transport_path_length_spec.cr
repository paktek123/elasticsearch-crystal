require "../spec_helper_base"
require "http/server"

# `:max_path_length`, against a local HTTP::Server (no cluster).
private def with_server(&)
  targets = [] of String
  server = HTTP::Server.new do |context|
    targets << context.request.resource
    context.response.content_type = "application/json"
    context.response.print "{}"
  end
  port = server.bind_tcp("127.0.0.1", 0).port
  spawn { server.listen }
  Fiber.yield
  begin
    yield port, targets
  ensure
    server.close
  end
end

private def client_for(port : Int32, settings)
  Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port}.merge(settings))
end

private def too_long(length : Int32, limit : Int32, &)
  error = expect_raises(ArgumentError, ":max_path_length (#{limit})") { yield }
  message = error.message.to_s
  message.should contain "#{length} bytes"
  message.should contain "http.max_initial_line_length"
  message
end

describe "Elasticsearch transport :max_path_length" do
  it "sends a target of exactly the limit and refuses one byte over" do
    with_server do |port, targets|
      client = client_for(port, {:max_path_length => 10})
      client.perform_request("GET", "abcdefghi")
      message = too_long(11, 10) { client.perform_request("GET", "abcdefghij") }
      message.should_not contain "abcdefghij"
      targets.should eq ["/abcdefghi"]
      client.close
    end
  end

  it "counts the percent-encoded query string without quoting it" do
    with_server do |port, targets|
      client = client_for(port, {:max_path_length => "16"})
      client.perform_request("GET", "_search", {"q" => "a:b"})
      too_long(17, 16) { client.perform_request("GET", "_search", {"q" => "a:bc"}) }.should_not contain "q="
      targets.should eq ["/_search?q=a%3Ab"]
      client.close
    end
  end

  it "counts the path of :url" do
    with_server do |port, targets|
      client = Elasticsearch::API::Client.new({:url => "http://127.0.0.1:#{port}/es", :max_path_length => 11})
      client.perform_request("GET", "_search")
      too_long(12, 11) { client.perform_request("GET", "_searchx") }
      targets.should eq ["/es/_search"]
      client.close
    end
  end

  it "checks the block form before it opens a connection" do
    server = TCPServer.new("127.0.0.1", 0)
    port = server.local_address.port
    server.close
    client = client_for(port, {:max_path_length => 10})
    # nothing listens on the port, so a connection attempt would raise ConnectionError
    too_long(11, 10) { client.perform_request("GET", "abcdefghij") { fail "the block was called" } }
    too_long(11, 10) { client.perform_request("GET", "abcdefghij") }
    client.close
  end

  it "is inherited by with_options children and namespace clients" do
    client = Elasticsearch::API::Client.new({:max_path_length => 10})
    child = client.with_options(request_timeout: 5)
    child.config.max_path_length.should eq 10
    too_long(11, 10) { child.perform_request("GET", "abcdefghij") }
    too_long(22, 10) { client.indices.get({:index => "a-long-index-name-000"}) }
    too_long(22, 10) { child.indices.get({:index => "a-long-index-name-000"}) }
    child.close
    client.close
  end

  it "has no check when unset or nil" do
    with_server do |port, targets|
      path = "a" * 6000
      [client_for(port, {:pool_size => 1}), client_for(port, {:max_path_length => nil})].each do |client|
        client.config.max_path_length.should be_nil
        client.perform_request("GET", path)
        client.close
      end
      targets.should eq ["/#{path}", "/#{path}"]
    end
  end

  it "rejects other values when the client is built" do
    [0, -1, "0", "-5", "abc", "1.5", "", "2147483648", 1.5, true, false].each do |value|
      expect_raises(ArgumentError, ":max_path_length") do
        Elasticsearch::API::Client.new({:max_path_length => value})
      end
    end
  end
end
