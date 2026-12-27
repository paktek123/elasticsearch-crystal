require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records what it receives. No Elasticsearch needed,
# and no library class is reopened, so these specs are safe to compile with others.
module WithOptionsSpec
  class Seen
    property headers = [] of HTTP::Headers
  end

  # A client subclass with its own `initialize`, as in the repo's spec helper.
  class SubClient < Elasticsearch::API::Client
    def initialize(settings : Hash)
      super(settings)
    end
  end

  def self.with_server(delay : Time::Span = 0.seconds, host : String = "127.0.0.1", &)
    seen = Seen.new
    server = HTTP::Server.new do |context|
      seen.headers << context.request.headers.dup
      sleep delay if delay > 0.seconds
      context.response.content_type = "application/json"
      context.response.print "{}" unless context.request.method == "HEAD"
    end
    address = server.bind_tcp host, 0
    spawn { server.listen }
    Fiber.yield
    begin
      yield address.port, seen
    ensure
      server.close
    end
  end
end

describe "Client#with_options" do
  it "sends the child's headers, opaque id and merges over the parent's headers" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :headers => {"X-Base" => "1", "X-Team" => "a"}})
      child = client.with_options(headers: {"X-Team" => "search"}, opaque_id: "req-42")
      child.cat.health
      h = seen.headers.last
      h["X-Base"].should eq "1"
      h["X-Team"].should eq "search"
      h["X-Opaque-Id"].should eq "req-42"
    end
  end

  it "does not change the parent client or its namespaces" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      client.cat.health # memoize a namespace client on the parent first
      client.with_options(headers: {"X-Team" => "search"})
      client.cat.health
      seen.headers.last["X-Team"]?.should be_nil
    end
  end

  it "applies options to namespace clients of the child, not the parent's memoized ones" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      client.indices.exists({:index => "x"}) # memoizes the parent's namespace client
      child = client.with_options(headers: {"X-Team" => "search"})
      child.indices.exists({:index => "x"})
      seen.headers.last["X-Team"].should eq "search"
    end
  end

  it "further children merge over the previous child" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      child = client.with_options(headers: {"X-A" => "1", "X-B" => "1"}).with_options(headers: {"X-B" => "2"})
      child.cat.health
      seen.headers.last["X-A"].should eq "1"
      seen.headers.last["X-B"].should eq "2"
    end
  end

  it "header merging is case-insensitive across children" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :headers => {"x-team" => "a"}})
      child = client.with_options(headers: {"X-Team" => "b"}).with_options(headers: {"x-team" => "c"})
      child.cat.health
      seen.headers.last.get("X-Team").should eq ["c"]
    end
  end

  it "applies options to features and migration namespaces of the child" do
    WithOptionsSpec.with_server do |port, seen|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      client.features.get_features
      client.migration.get_feature_upgrade_status
      child = client.with_options(headers: {"X-Team" => "search"})
      child.features.get_features
      seen.headers.last["X-Team"].should eq "search"
      child.migration.get_feature_upgrade_status
      seen.headers.last["X-Team"].should eq "search"
    end
  end

  it "works on a subclass that defines its own initialize" do
    WithOptionsSpec.with_server do |port, seen|
      client = WithOptionsSpec::SubClient.new({:host => "127.0.0.1", :port => port})
      child = client.with_options(headers: {"X-Team" => "search"})
      child.should be_a(WithOptionsSpec::SubClient)
      child.cat.health
      seen.headers.last["X-Team"].should eq "search"
    end
  end

  it "request_timeout limits the read time" do
    WithOptionsSpec.with_server(delay: 3.seconds) do |port, _|
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      child = client.with_options(request_timeout: 1)
      expect_raises(Elasticsearch::ConnectionTimeout) { child.cat.health }
    end
  end

  it "rejects header names and values with CR or LF" do
    client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1})
    expect_raises(ArgumentError) { client.with_options(headers: {"X-A\r\nEvil" => "1"}).cat.health }
    expect_raises(ArgumentError) { client.with_options(headers: {"X-A" => "v\r\nEvil: 1"}).cat.health }
  end

  describe "api_key" do
    it "is refused over plain http unless :allow_insecure_auth is set" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1})
      expect_raises(ArgumentError, /allow_insecure_auth/) { client.with_options(api_key: "secret-key") }
    end

    it "is sent as an ApiKey Authorization header when explicitly allowed" do
      WithOptionsSpec.with_server do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :allow_insecure_auth => true})
        client.with_options(api_key: "abc123").cat.health
        seen.headers.last["Authorization"].should eq "ApiKey abc123"
      end
    end

    it "refuses an Authorization header over plain http unless :allow_insecure_auth is set" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1})
      expect_raises(ArgumentError, /allow_insecure_auth/) { client.with_options(headers: {"authorization" => "Basic zzz"}) }
    end

    it "allows an Authorization header over https" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :scheme => "https"})
      client.with_options(headers: {"Authorization" => "Basic zzz"}).should be_a(Elasticsearch::API::Client)
    end

    it "replaces client-level credentials and reaches every namespace" do
      WithOptionsSpec.with_server do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :scheme => "http", :allow_insecure_auth => true, :bearer_token => "old"})
        child = client.with_options(api_key: "abc123")
        child.indices.exists({:index => "x"})
        child.security.authenticate
        seen.headers.each { |h| h["Authorization"].should eq "ApiKey abc123" }
      end
    end

    it "replaces an Authorization header inherited through the parent's :headers" do
      WithOptionsSpec.with_server do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :allow_insecure_auth => true, :headers => {"authorization" => "Basic parent", "X-Keep" => "1"}})
        client.with_options(api_key: "abc123").cat.health
        seen.headers.last.get("Authorization").should eq ["ApiKey abc123"]
        seen.headers.last["X-Keep"].should eq "1"
      end
    end

    it "refuses api_key together with an Authorization header in the same call" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :scheme => "https"})
      expect_raises(ArgumentError, /not both/) { client.with_options(api_key: "abc123", headers: {"Authorization" => "Basic zzz"}) }
    end

    {"127.0.0.1" => "127.0.0.1", "::1" => "[::1]"}.each do |bind, url_host|
      it "replaces credentials in :url on #{url_host}, leaving the parent's" do
        WithOptionsSpec.with_server(host: bind) do |port, seen|
          client = Elasticsearch::API::Client.new({:url => "http://user:pass@#{url_host}:#{port}", :allow_insecure_auth => true})
          child = client.with_options(api_key: "abc123")
          child.cat.health
          child.indices.exists({:index => "x"})
          seen.headers.map { |h| h["Authorization"] }.should eq ["ApiKey abc123", "ApiKey abc123"]

          basic = "Basic #{Base64.strict_encode("user:pass")}"
          client.cat.health
          seen.headers.last["Authorization"].should eq basic
          client.with_options(opaque_id: "req-1").cat.health
          seen.headers.last["Authorization"].should eq basic
        end
      end
    end

    it "keeps the scheme, host and default port of a :url without a port" do
      client = Elasticsearch::API::Client.new({:url => "https://user:pass@es.example"})
      child = client.with_options(api_key: "abc123")
      child.@config.base_url.should eq "https://es.example:9200"
      child.@config.user.should be_nil
    end

    it "still refuses a client built with both userinfo in :url and :api_key" do
      expect_raises(ArgumentError, /cannot be combined/) do
        Elasticsearch::API::Client.new({:url => "https://user:pass@localhost:9200", :api_key => "abc123"})
      end
    end

    it "never appears in inspect or to_s output" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 9200, :allow_insecure_auth => true})
      child = client.with_options(api_key: "abc123").with_options(headers: {"Authorization" => "Basic zzz"})
      child.inspect.should_not contain("abc123")
      child.to_s.should_not contain("abc123")
      child.inspect.should_not contain("zzz")
    end
  end
end
