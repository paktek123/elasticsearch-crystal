require "../spec_helper_base"
require "http/server"

# Runs the block against a local server and returns the headers it received.
private def recorded_headers(extra, &) : Array(HTTP::Headers)
  requests = [] of HTTP::Headers
  server = HTTP::Server.new do |context|
    requests << context.request.headers.dup
    context.request.body.try &.gets_to_end # drain, so the connection can be reused
    context.response.content_type = "application/json"
    context.response.print "{}"
  end
  address = server.bind_tcp "127.0.0.1", 0
  spawn { server.listen }
  Fiber.yield
  client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port}.merge(extra))
  begin
    yield client
  ensure
    client.close
    server.close
  end
  requests
end

private def send_requests(client)
  client.perform_request("GET", "_search")
  client.perform_request("POST", "idx/_doc", {} of String => String, {"a" => "b"})
  client.bulk({:body => [{"index" => {"_index" => "idx"}}, {"a" => "b"}]})
  client.msearch({:body => [{"index" => "idx"}, {"query" => {"match_all" => {} of String => String}}]})
  client.indices.exists({:index => "idx"})
end

describe ":server_mode" do
  it "sends the API version and plain media types on every request when serverless" do
    requests = recorded_headers({:server_mode => :serverless, :compatibility_version => 8, :verify_product => 0}) do |client|
      send_requests(client)
    end

    requests.size.should eq 5
    requests.each do |headers|
      headers["elastic-api-version"].should eq "2023-10-31"
      headers["Accept"].should eq "application/json"
    end
    requests.map(&.["Content-Type"]).should eq ["application/json", "application/json",
                                                "application/x-ndjson", "application/x-ndjson", "application/json"]
  end

  it "leaves stack mode headers unchanged, by default and when set explicitly" do
    [{} of Symbol => Symbol, {:server_mode => :stack}].each do |settings|
      requests = recorded_headers(settings) { |client| send_requests(client) }

      requests.size.should eq 5
      requests.each do |headers|
        headers["elastic-api-version"]?.should be_nil
        headers["Accept"]?.should_not eq "application/json"
        headers["Content-Encoding"]?.should be_nil
      end
    end
  end

  it "compresses request bodies by default when serverless, unless :compression is set" do
    body = {"a" => "b"}
    {
      {:server_mode => "serverless"} => "gzip",
      {:server_mode => "serverless", :compression => false} => nil,
      {:server_mode => "stack", :compression => true} => "gzip",
      {:server_mode => "serverless", :compression => "false"} => nil,
    }.each do |settings, encoding|
      requests = recorded_headers(settings) do |client|
        client.perform_request("POST", "idx/_doc", {} of String => String, body)
      end
      requests.first["Content-Encoding"]?.should eq encoding
    end
  end

  it "keeps the mode on a with_options child client" do
    requests = recorded_headers({:server_mode => :serverless}) do |client|
      child = client.with_options(opaque_id: "abc")
      child.indices.exists({:index => "idx"})
      child.close
    end

    requests.first["elastic-api-version"].should eq "2023-10-31"
  end

  it "rejects other values" do
    [:cloud, "Serverless", ""].each do |value|
      expect_raises(ArgumentError, ":server_mode must be :stack or :serverless") do
        Elasticsearch::API::Client.new({:server_mode => value})
      end
    end
  end
end
