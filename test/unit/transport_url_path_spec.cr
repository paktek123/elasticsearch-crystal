require "../spec_helper_base"
require "http/server"

# A path in `:url`, against a local HTTP::Server (no cluster).
module UrlPathSpec
  class Recorder < Elasticsearch::Instrumentation
    getter paths = [] of String

    def after_request(event : Elasticsearch::RequestEvent) : Nil
      @paths << event.path
    end
  end

  def self.with_server(&)
    targets = [] of String
    server = HTTP::Server.new do |context|
      targets << context.request.resource
      context.response.headers["X-Elastic-Product"] = "Elasticsearch"
      context.response.content_type = "application/json"
      context.response.print "{}"
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    begin
      yield address.port, targets
    ensure
      server.close
    end
  end
end

describe "Elasticsearch::API::Client with a path in :url" do
  {"/es", "/es/", "//es//"}.each do |path|
    it "puts #{path.inspect} before every request path" do
      UrlPathSpec.with_server do |port, targets|
        recorder = UrlPathSpec::Recorder.new
        client = Elasticsearch::API::Client.new({:url => "http://127.0.0.1:#{port}#{path}", :instrumentation => recorder})
        client.perform_request("GET", "_search", {"size" => "1"})
        client.perform_request("GET", "/_search")
        client.perform_request("GET", "")
        targets.should eq(["/es/_search?size=1", "/es/_search", "/es/"])
        recorder.paths.should eq(["/es/_search", "/es/_search", "/es/"])
        client.close
      end
    end
  end

  it "applies to streaming requests, namespace clients and with_options children" do
    UrlPathSpec.with_server do |port, targets|
      client = Elasticsearch::API::Client.new({:url => "http://127.0.0.1:#{port}/a/b%20c"})
      client.perform_request("GET", "_search") { |response| response.body_io.gets_to_end }
      client.indices.get({:index => "logs"})
      child = client.with_options(opaque_id: "x")
      child.perform_request("GET", "_cat")
      child.indices.get({:index => "logs"})
      targets.should eq(["/a/b%20c/_search", "/a/b%20c/logs", "/a/b%20c/_cat", "/a/b%20c/logs"])
      child.close
      client.close
    end
  end

  it "keeps the path when with_options replaces credentials given in :url" do
    UrlPathSpec.with_server do |port, targets|
      client = Elasticsearch::API::Client.new({:url => "http://u:p@127.0.0.1:#{port}/es", :allow_insecure_auth => true})
      child = client.with_options(api_key: "key")
      child.perform_request("GET", "_search")
      targets.should eq(["/es/_search"])
      child.close
    end
  end

  it "applies to requests through :proxy" do
    UrlPathSpec.with_server do |port, targets|
      client = Elasticsearch::API::Client.new({:url => "http://elasticsearch.test:9200/es", :proxy => "http://127.0.0.1:#{port}"})
      client.perform_request("GET", "_search")
      # the stand-in receives the absolute-form target
      targets.size.should eq(1)
      targets.first.should end_with("elasticsearch.test:9200/es/_search")
      client.close
    end
  end

  it "changes nothing for an empty path or /" do
    {"", "/"}.each do |path|
      UrlPathSpec.with_server do |port, targets|
        client = Elasticsearch::API::Client.new({:url => "http://127.0.0.1:#{port}#{path}"})
        client.perform_request("GET", "_search")
        targets.should eq(["/_search"])
        client.close
      end
    end
  end

  it "rejects a query, fragment or unencoded path without quoting the URL" do
    {"/es?token=secret", "/es#secret", "?secret=1", "/secret path"}.each do |suffix|
      error = expect_raises(ArgumentError) do
        Elasticsearch::API::Client.new({:url => "https://user:secret@example.com#{suffix}"})
      end
      error.message.to_s.should_not contain("secret")
      error.message.to_s.should_not contain("example.com")
    end
  end

  it "rejects sniffing together with a path" do
    {:sniff_on_start, :sniff_on_node_failure, :sniff_interval}.each do |key|
      settings = Elasticsearch::API::Common::Settings{:url => "http://localhost:9200/es"}
      settings[key] = key == :sniff_interval ? 60 : true
      expect_raises(ArgumentError, "path in `:url`") { Elasticsearch::API::Client.new(settings) }
      settings[:url] = "http://localhost:9200/"
      Elasticsearch::API::Client.new(settings)
    end
  end

  it "rejects an unencoded @ or / in the password of a URL with a path" do
    {"http://user:p@secret@example.com:9200/es",
     "http://user:12/secret@example.com",
     "http://user:12/secret@example.com:9200",
     "http://user:12/secret@example.com:9200/es",
     "http://user:/secret@example.com:9200/es"}.each do |url|
      error = expect_raises(ArgumentError) do
        Elasticsearch::API::Client.new({:url => url, :allow_insecure_auth => true})
      end
      error.message.to_s.should_not contain("secret")
      error.message.to_s.should_not contain("example.com")

      error = expect_raises(ArgumentError) { Elasticsearch::API::Client.new({:hosts => [url]}) }
      error.message.to_s.should_not contain("secret")
    end
  end

  it "accepts a percent-encoded @ and / in the password and @ in the path" do
    client = Elasticsearch::API::Client.new({:url => "https://user:a%40b%2Fc@example.com:443/es%40x"})
    client.config.path_prefix.should eq("/es%40x")
  end

  it "rejects a path together with :cloud_id" do
    cloud_id = "name:#{Base64.strict_encode("example.com$abc$def")}"
    expect_raises(ArgumentError, ":cloud_id") do
      Elasticsearch::API::Client.new({:url => "https://x.example.com/es", :cloud_id => cloud_id, :api_key => "key"})
    end
  end

  it "refuses request paths with a . or .. segment" do
    UrlPathSpec.with_server do |port, targets|
      client = Elasticsearch::API::Client.new({:url => "http://127.0.0.1:#{port}/es"})
      {".", "..", "../_search", "a/../b", "a/./b", "/a/..", "%2e%2e/x", "a/%2E/b",
       ".%2e/x", "a%2F..%2Fb", "a%5C..", "a\\..\\b"}.each do |path|
        expect_raises(ArgumentError, "segment") { client.perform_request("GET", path) }
        expect_raises(ArgumentError, "segment") do
          client.perform_request("GET", path) { |response| response.body_io.gets_to_end }
        end
      end
      targets.should be_empty

      client.perform_request("GET", ".kibana/_doc/a..b")
      client.perform_request("GET", "_search", {"q" => ".."})
      targets.should eq(["/es/.kibana/_doc/a..b", "/es/_search?q=.."])
      client.close
    end
  end

  it "still rejects :hosts entries with a path" do
    expect_raises(ArgumentError, ":hosts entry 0") do
      Elasticsearch::API::Client.new({:hosts => ["http://localhost:9200/es"]})
    end
  end
end
