require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records the headers it receives. No Elasticsearch needed.
module HeadersTestHelper
  LAST       = [] of HTTP::Headers
  LAST_QUERY = [] of String

  def self.with_server(&)
    server = HTTP::Server.new do |ctx|
      LAST.clear
      LAST << ctx.request.headers.dup
      LAST_QUERY.clear
      LAST_QUERY << ctx.request.resource
      ctx.response.content_type = "application/json"
      ctx.response.print "{}" unless ctx.request.method == "HEAD"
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

  def self.client(port, extra = {} of Symbol => String | Int32 | Bool | Hash(String, String))
    settings = Elasticsearch::API::Common::Settings{:host => "127.0.0.1", :port => port}
    extra.each { |k, v| settings[k] = v }
    Elasticsearch::API::Client.new(settings)
  end
end

describe "Transport headers" do
  it "rejects a per-request Authorization header on a client with credentials" do
    HeadersTestHelper.with_server do |port|
      base = {:scheme => "http", :host => "127.0.0.1", :port => port, :allow_insecure_auth => true}
      header = {"AUTHORIZATION" => "Bearer s3cret"}
      [{:api_key => "k3y"}, {:bearer_token => "t0ken"}, {:user => "u", :password => "pw"}].each do |auth|
        client = Elasticsearch::API::Client.new(base.merge(auth))
        {client, client.with_options(opaque_id: "job"), client.cat}.each do |target|
          error = expect_raises(ArgumentError, /Authorization header/) { target.perform_request("GET", "", headers: header) }
          error.message.to_s.should_not contain("s3cret")
          expect_raises(ArgumentError, /Authorization header/) { target.perform_request("GET", "", headers: header) { } }
        end
        # Other headers are unaffected, and `with_options` still replaces the credentials
        client.perform_request("GET", "", headers: {"X-Trace" => "abc"})
        client.with_options(headers: header).perform_request("GET", "")
        HeadersTestHelper::LAST.first["Authorization"].should eq "Bearer s3cret"
      end
    end
  end

  it "applies the :scheme rule to an Authorization header of the client or of a request" do
    header = {"authorization" => "Basic x"}
    HeadersTestHelper.with_server do |port|
      expect_raises(ArgumentError, /allow_insecure_auth/) { Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :headers => header}) }
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      expect_raises(ArgumentError, /allow_insecure_auth/) { client.perform_request("GET", "", headers: header) }
      expect_raises(ArgumentError, /allow_insecure_auth/) { client.perform_request("GET", "", headers: header) { } }

      Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :headers => header, :allow_insecure_auth => true}).perform_request("GET", "")
      HeadersTestHelper::LAST.first["Authorization"].should eq "Basic x"
    end
    Elasticsearch::API::Client.new({:url => "https://localhost:9200", :headers => header})
    Elasticsearch::API::Client.new({:hosts => ["https://localhost:9200"], :headers => header})
  end

  it "expects a percent-encoded request path" do
    HeadersTestHelper.with_server do |port|
      client = HeadersTestHelper.client(port)
      HeadersTestHelper::LAST_QUERY.clear
      {"a b", "a\tb", "a\r\nb", "a\u007Fb", "a?b c"}.each do |path|
        expect_raises(ArgumentError, /Request path/) { client.perform_request("GET", path) }
        expect_raises(ArgumentError, /Request path/) { client.perform_request("GET", path) { } }
      end
      HeadersTestHelper::LAST_QUERY.should be_empty
      client.perform_request("GET", "a%20b/_search", {"q" => "c d"})
      HeadersTestHelper::LAST_QUERY.first.should eq "/a%20b/_search?q=c+d"
    end
  end

  %w(GET POST PUT DELETE HEAD).each do |method|
    it "sends default, client and per-request headers on #{method}" do
      HeadersTestHelper.with_server do |port|
        extra = {:headers => {"X-Client" => "c", "X-Both" => "client"}, :opaque_id_prefix => "app-"} of Symbol => String | Int32 | Bool | Hash(String, String)
        client = HeadersTestHelper.client(port, extra)
        client.perform_request(method, "idx", {} of String => String, {"a" => "b"}, {"X-Both" => "request"}, "job-1")
        h = HeadersTestHelper::LAST.first
        h["User-Agent"].should eq "elasticsearch-crystal/#{Elasticsearch::API::VERSION} (Crystal #{Crystal::VERSION})"
        h["x-elastic-client-meta"].should eq "es=#{Elasticsearch::API::VERSION},cr=#{Crystal::VERSION},t=#{Elasticsearch::API::VERSION}"
        h["X-Opaque-Id"].should eq "app-job-1"
        h["X-Client"].should eq "c"
        h["X-Both"].should eq "request"
        HeadersTestHelper::LAST_QUERY.first.should_not contain("opaque")
      end
    end
  end

  it "takes :opaque_id from params and never puts it in the query string" do
    HeadersTestHelper.with_server do |port|
      HeadersTestHelper.client(port).perform_request("GET", "idx", {:opaque_id => "abc", :pretty => "true"})
      HeadersTestHelper::LAST.first["X-Opaque-Id"].should eq "abc"
      HeadersTestHelper::LAST_QUERY.first.should_not contain("opaque")
      HeadersTestHelper::LAST_QUERY.first.should contain("pretty")
    end
  end

  it "sends :opaque_id passed to action methods, including namespaced ones" do
    HeadersTestHelper.with_server do |port|
      client = HeadersTestHelper.client(port)
      client.get({:index => "idx", :id => "1", :opaque_id => "job-9"})
      HeadersTestHelper::LAST.first["X-Opaque-Id"].should eq "job-9"
      HeadersTestHelper::LAST_QUERY.first.should_not contain("opaque")

      client.cat.indices({:format => "json", :opaque_id => "cat-1"})
      HeadersTestHelper::LAST.first["X-Opaque-Id"].should eq "cat-1"
      HeadersTestHelper::LAST_QUERY.first.should_not contain("opaque")
    end
  end

  it "can disable the meta header and override User-Agent" do
    HeadersTestHelper.with_server do |port|
      extra = {:enable_meta_header => false, :headers => {"User-Agent" => "mine"}} of Symbol => String | Int32 | Bool | Hash(String, String)
      HeadersTestHelper.client(port, extra).perform_request("GET", "idx")
      h = HeadersTestHelper::LAST.first
      h.has_key?("x-elastic-client-meta").should be_false
      h["User-Agent"].should eq "mine"
      h.has_key?("X-Opaque-Id").should be_false
    end
  end

  it "rejects CR/LF in header names and values" do
    client = HeadersTestHelper.client(1)
    expect_raises(ArgumentError) { client.build_headers({"X-A" => "v\r\nEvil: 1"}) }
    expect_raises(ArgumentError) { client.build_headers({"X-A\nB" => "v"}) }
    expect_raises(ArgumentError) { client.build_headers(nil, "id\ninjected") }
  end
end

describe "Transport query params" do
  it "sends query params on PUT requests" do
    HeadersTestHelper.with_server do |port|
      client = HeadersTestHelper.client(port)
      client.perform_request("PUT", "idx/_split/dst", {"timeout" => "1m", "wait_for_active_shards" => "2"}, {"a" => "b"})
      HeadersTestHelper::LAST_QUERY.first.should eq "/idx/_split/dst?timeout=1m&wait_for_active_shards=2"
    end
  end

  it "does not send path or body arguments as query params on PUT" do
    HeadersTestHelper.with_server do |port|
      client = HeadersTestHelper.client(port)
      client.indices.put_alias({:index => "test", :name => "a", :body => {"filter" => {"term" => {"x" => "y"}}}})
      HeadersTestHelper::LAST_QUERY.first.should eq "/test/_alias/a"

      client.indices.put_settings({:index => "test", :body => {"index" => {"number_of_replicas" => 0}}, :master_timeout => "5s"})
      HeadersTestHelper::LAST_QUERY.first.should eq "/test/_settings?master_timeout=5s"
    end
  end
end
