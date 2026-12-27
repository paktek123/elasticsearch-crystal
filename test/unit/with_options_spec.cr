require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records what it receives. No Elasticsearch needed,
# and no library class is reopened, so these specs are safe to compile with others.
module WithOptionsSpec
  class Seen
    property headers = [] of HTTP::Headers
    property targets = [] of String
  end

  # A client subclass with its own `initialize`, as in the repo's spec helper.
  class SubClient < Elasticsearch::API::Client
    def initialize(settings : Hash)
      super(settings)
    end
  end

  class StaticToken < Elasticsearch::TokenProvider
    def token : String
      "old"
    end
  end

  def self.with_server(delay : Time::Span = 0.seconds, host : String = "127.0.0.1", status : Int32 = 200, &)
    seen = Seen.new
    server = HTTP::Server.new do |context|
      seen.headers << context.request.headers.dup
      seen.targets << context.request.resource
      context.response.status_code = status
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

    it "is replaced by an Authorization header, which reaches every namespace" do
      WithOptionsSpec.with_server do |port, seen|
        {
          {:host => "127.0.0.1", :port => port, :scheme => "http", :api_key => "parent"},
          {:host => "127.0.0.1", :port => port, :scheme => "http", :user => "u", :password => "p"},
          {:url => "http://u:p@127.0.0.1:#{port}"},
          {:host => "127.0.0.1", :port => port, :headers => {"authorization" => "Basic parent"}},
        }.each do |settings|
          client = Elasticsearch::API::Client.new(settings.merge({:allow_insecure_auth => true}))
          client.cat.health
          before = seen.headers.last["Authorization"]
          child = client.with_options(headers: {"AUTHORIZATION" => "Basic child"})
          child.perform_request("GET", "")
          child.cat.health
          seen.headers.last(2).each { |h| h.get("Authorization").should eq ["Basic child"] }
          client.cat.health
          seen.headers.last["Authorization"].should eq before
        end
      end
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

  describe "ignore" do
    it "applies to every request of the child and its namespaces, not to the parent" do
      WithOptionsSpec.with_server(status: 404) do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
        child = client.with_options(ignore: 404)
        child.indices.delete({:index => "x"})
        child.get({:index => "x", :id => "1"})
        seen.targets.should eq ["/x", "/x/_doc/1"]
        expect_raises(Elasticsearch::NotFoundError) { client.indices.delete({:index => "x"}) }
      end
    end

    it "accepts an Array and is inherited by further children" do
      WithOptionsSpec.with_server(status: 409) do |port, _|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
        child = client.with_options(ignore: [404, 409])
        child.with_options(opaque_id: "a").perform_request("GET", "_cluster/health").status.should eq 409
        expect_raises(Elasticsearch::ConflictError) { child.with_options(ignore: [] of Int32).cat.health }
      end
    end

    it "is replaced by an :ignore argument on a call" do
      WithOptionsSpec.with_server(status: 404) do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
        child = client.with_options(ignore: 404)
        expect_raises(Elasticsearch::NotFoundError) { child.indices.delete({:index => "x", :ignore => 409}) }
        seen.targets.last.should eq "/x"
      end
    end

    it "keeps exists-style APIs returning false" do
      WithOptionsSpec.with_server(status: 404) do |port, _|
        child = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port}).with_options(ignore: 404)
        child.exists({:index => "x", :id => "1"}).should be_false
        child.exists_source({:index => "x", :id => "1"}).should be_false
        child.indices.exists({:index => "x"}).should be_false
        child.indices.exists_alias({:index => "x", :name => "x"}).should be_false
        child.indices.exists_template({:name => "x"}).should be_false
        child.indices.exists_index_template({:name => "x"}).should be_false
        child.cluster.exists_component_template({:name => "x"}).should be_false
      end
    end
  end

  describe "retry options" do
    it "override the parent's values, including 0 and false, and leave the parent unchanged" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :max_retries => 5, :retry_on_timeout => true,
                                               :retry_backoff_base => 1, :retry_backoff_cap => 2})
      child = client.with_options(max_retries: 0, retry_on_status: [500], retry_on_timeout: false, retry_backoff_base: 0, retry_backoff_cap: 0)
      child.config.max_retries.should eq 0
      child.config.retry_on_status.should eq [500]
      child.config.retry_on_timeout?.should be_false
      child.config.retry_backoff_base.should eq 0
      child.config.retry_backoff_cap.should eq 0
      client.config.max_retries.should eq 5
      client.config.retry_on_status.should eq [429, 502, 503, 504]
      client.config.retry_on_timeout?.should be_true
      client.config.retry_backoff_cap.should eq 2
    end

    it "are inherited when left out, and reach namespace clients" do
      WithOptionsSpec.with_server(status: 503) do |port, seen|
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :max_retries => 0})
        child = client.with_options(max_retries: 2).with_options(opaque_id: "a")
        expect_raises(Elasticsearch::ApiError) { child.indices.get({:index => "x"}) }
        seen.targets.size.should eq 3
        expect_raises(Elasticsearch::ApiError) { client.indices.get({:index => "x"}) }
        seen.targets.size.should eq 4
      end
    end

    it "are validated like the client settings" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1})
      expect_raises(ArgumentError, /max_retries/) { client.with_options(max_retries: -1) }
      expect_raises(ArgumentError, /retry_on_status/) { client.with_options(retry_on_status: [200]) }
      expect_raises(ArgumentError, /retry_on_timeout/) { client.with_options(retry_on_timeout: "yes") }
      expect_raises(ArgumentError, /retry_backoff_base/) { client.with_options(retry_backoff_base: -1) }
      expect_raises(ArgumentError, /retry_backoff_cap/) { client.with_options(retry_backoff_base: 2, retry_backoff_cap: 1) }
    end
  end

  describe "bearer_token and user/password" do
    basic = "Basic #{Base64.strict_encode("new-user:new-pass")}"
    forms = {
      "bearer_token"  => {->(c : Elasticsearch::API::Client) { c.with_options(bearer_token: "new-token") }, "Bearer new-token"},
      "user/password" => {->(c : Elasticsearch::API::Client) { c.with_options(user: "new-user", password: "new-pass") }, basic},
    }
    parents = {
      "api_key"              => {:api_key => "old"},
      "api_key_id"           => {:api_key_id => "id", :api_key => "old"},
      "bearer_token"         => {:bearer_token => "old"},
      "token_provider"       => {:token_provider => WithOptionsSpec::StaticToken.new},
      "user and password"    => {:user => "old", :password => "old"},
      "Authorization header" => {:headers => {"authorization" => "Basic old"}},
    }

    forms.each do |form, (build, expected)|
      parents.each do |kind, credentials|
        it "#{form} replaces the parent's #{kind}, for namespaces too" do
          WithOptionsSpec.with_server do |port, seen|
            settings = Hash(Symbol, String | Int32 | Bool | Hash(String, String) | Elasticsearch::TokenProvider){
              :host => "127.0.0.1", :port => port, :scheme => "http", :allow_insecure_auth => true,
            }
            credentials.each { |k, v| settings[k] = v }
            client = Elasticsearch::API::Client.new(settings)
            client.cat.health
            before = seen.headers.last.get("Authorization")

            child = build.call(client)
            child.cat.health
            child.indices.exists({:index => "x"})
            seen.headers.last(2).each { |h| h.get("Authorization").should eq [expected] }

            client.cat.health
            seen.headers.last.get("Authorization").should eq before
          end
        end
      end

      it "#{form} replaces credentials in :url" do
        WithOptionsSpec.with_server do |port, seen|
          client = Elasticsearch::API::Client.new({:url => "http://old:old@127.0.0.1:#{port}", :allow_insecure_auth => true})
          child = build.call(client)
          child.cat.health
          seen.headers.last.get("Authorization").should eq [expected]
          child.inspect.should_not contain("old:old")
        end
      end

      it "#{form} is refused over plain http unless :allow_insecure_auth is set" do
        client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1})
        expect_raises(ArgumentError, /allow_insecure_auth/) { build.call(client) }
      end

      it "#{form} keeps the parent's https scheme" do
        client = Elasticsearch::API::Client.new({:url => "https://es.example"})
        build.call(client).@config.base_url.should eq "https://es.example:9200"
      end
    end

    it "replaces the credentials of a previous child" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :scheme => "https"})
      child = client.with_options(user: "u", password: "p").with_options(bearer_token: "t")
      child.@config.user.should be_nil
      child.@config.authorization_header.should eq "Bearer t"
      child.with_options(api_key: "k").@config.authorization_header.should eq "ApiKey k"
    end

    it "redacts the new credentials in inspect, to_s, pp and settings" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :scheme => "https"})
      {client.with_options(bearer_token: "s3cret"), client.with_options(user: "u", password: "s3cret")}.each do |child|
        output = String.build { |io| PrettyPrint.format(child, io, 80); io << child.inspect << child.to_s << child.settings << child.indices.inspect << child.config.inspect }
        output.should_not contain("s3cret")
        output.should_not contain(Base64.strict_encode("u:s3cret"))
      end
    end

    it "raises for more than one kind of credential or half of user/password, without the values" do
      client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => 1, :scheme => "https"})
      header = {"Authorization" => "Basic s3cret"}
      calls = [
        -> { client.with_options(api_key: "s3cret", bearer_token: "s3cret") },
        -> { client.with_options(api_key: "s3cret", user: "u", password: "s3cret") },
        -> { client.with_options(bearer_token: "s3cret", user: "u", password: "s3cret") },
        -> { client.with_options(bearer_token: "s3cret", headers: header) },
        -> { client.with_options(user: "u", password: "s3cret", headers: header) },
        -> { client.with_options(user: "s3cret") },
        -> { client.with_options(password: "s3cret") },
        -> { client.with_options(bearer_token: "s3cret\n") },
        -> { client.with_options(bearer_token: "") },
        -> { client.with_options(user: "", password: "s3cret") },
      ]
      calls.each do |call|
        error = expect_raises(ArgumentError) { call.call }
        error.message.to_s.should_not contain("s3cret")
      end
    end
  end
end
