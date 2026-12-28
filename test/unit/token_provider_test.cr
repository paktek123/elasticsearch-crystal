require "spec"
require "log"
require "http/server"
require "../../src/elasticsearch/api"

private class SequenceProvider < Elasticsearch::TokenProvider
  getter calls = 0

  def initialize(@tokens : Array(String))
  end

  def token : String
    @calls += 1
    @tokens[Math.min(@calls, @tokens.size) - 1]
  end
end

private class FailingProvider < Elasticsearch::TokenProvider
  def token : String
    raise IO::Error.new("identity provider unavailable")
  end
end

# Yields the port and the Authorization header of every request received.
private def with_server(status = 200, &)
  received = [] of String?
  server = HTTP::Server.new do |context|
    received << context.request.headers["Authorization"]?
    context.response.status_code = status
    context.response.content_type = "application/json"
    context.response.print "{}"
  end
  port = server.bind_unused_port.port
  spawn { server.listen }
  # Let `listen` start, so that a test making no request cannot close the server first.
  Fiber.yield
  begin
    yield port, received
  ensure
    server.close
  end
end

private def client_for(port, provider)
  Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port, :scheme => "http", :allow_insecure_auth => true, :token_provider => provider})
end

describe "Elasticsearch::TokenProvider" do
  it "is asked for each request, through namespaces too" do
    with_server do |port, received|
      provider = SequenceProvider.new(["first-token", "second-token", "third-token"])
      client = client_for(port, provider)
      client.perform_request("GET", "")
      client.perform_request("GET", "")
      client.cat.indices
      received.should eq ["Bearer first-token", "Bearer second-token", "Bearer third-token"]
      provider.calls.should eq 3
    end
  end

  it "is asked before a streamed request" do
    with_server do |port, received|
      client = client_for(port, SequenceProvider.new(["stream-token"]))
      client.perform_request("GET", "") { |response| response.body_io.gets_to_end }
      received.should eq ["Bearer stream-token"]
    end
  end

  it "is asked once for a request that is retried" do
    with_server(503) do |port, received|
      provider = SequenceProvider.new(["retry-token", "other-token"])
      expect_raises(Elasticsearch::ApiError) { client_for(port, provider).perform_request("GET", "") }
      received.size.should eq 4
      received.uniq.should eq ["Bearer retry-token"]
      provider.calls.should eq 1
    end
  end

  it "rejects a per-request Authorization header without asking for a token" do
    with_server do |port, received|
      provider = SequenceProvider.new(["provided"])
      expect_raises(ArgumentError, /Authorization header/) do
        client_for(port, provider).perform_request("GET", "", headers: {"authorization" => "Basic other"})
      end
      received.should be_empty
      provider.calls.should eq 0
    end
  end

  it "passes on the provider's exception and sends nothing" do
    with_server do |port, received|
      client = client_for(port, FailingProvider.new)
      expect_raises(IO::Error, "identity provider unavailable") { client.perform_request("GET", "") }
      expect_raises(IO::Error, "identity provider unavailable") { client.perform_request("GET", "") { } }
      received.should be_empty
    end
  end

  it "raises for an empty or blank token and sends nothing" do
    with_server do |port, received|
      ["", " \t\n"].each do |token|
        client = client_for(port, SequenceProvider.new([token]))
        expect_raises(ArgumentError, /empty or blank token/) { client.perform_request("GET", "") }
      end
      received.should be_empty
    end
  end

  it "rejects control characters without quoting the token" do
    with_server do |port, received|
      client = client_for(port, SequenceProvider.new(["secret\r\nX-Injected: 1"]))
      error = expect_raises(ArgumentError) { client.perform_request("GET", "") }
      error.message.should eq ":token_provider returned a token with control characters"
      received.should be_empty
    end
  end

  it "defaults to https and refuses plain http without the opt-in" do
    provider = SequenceProvider.new(["t"])
    Elasticsearch::API::Client.new({:host => "localhost", :token_provider => provider}).config.scheme.should eq "https"
    expect_raises(ArgumentError, /plain http/) do
      Elasticsearch::API::Client.new({:host => "localhost", :scheme => "http", :token_provider => provider})
    end
  end

  it "rejects every other credential" do
    provider = SequenceProvider.new(["t"])
    message = /:token_provider cannot be combined/
    expect_raises(ArgumentError, message) { Elasticsearch::API::Client.new({:token_provider => provider, :bearer_token => "b"}) }
    expect_raises(ArgumentError, message) { Elasticsearch::API::Client.new({:token_provider => provider, :api_key => "k"}) }
    expect_raises(ArgumentError, message) { Elasticsearch::API::Client.new({:token_provider => provider, :user => "u"}) }
    expect_raises(ArgumentError, message) { Elasticsearch::API::Client.new({:token_provider => provider, :url => "https://u:p@localhost:9200"}) }
    expect_raises(ArgumentError, message) do
      Elasticsearch::API::Client.new({:token_provider => provider, :headers => {"AUTHORIZATION" => "Basic x"}})
    end
  end

  it "rejects a value that is not a provider without quoting it" do
    error = expect_raises(ArgumentError) { Elasticsearch::API::Client.new({:token_provider => "raw-secret-token"}) }
    error.message.should eq ":token_provider must be an Elasticsearch::TokenProvider, got String"
  end

  it "is replaced by with_options(api_key:) and kept by other children" do
    with_server do |port, received|
      parent = client_for(port, SequenceProvider.new(["provided"]))
      keyed = parent.with_options(api_key: "child-key")
      keyed.perform_request("GET", "")
      keyed.cat.indices
      parent.with_options(opaque_id: "x").perform_request("GET", "")
      parent.with_options(headers: {"X-Team" => "ops"}).cat.indices
      parent.perform_request("GET", "")
      received.should eq ["ApiKey child-key", "ApiKey child-key", "Bearer provided", "Bearer provided", "Bearer provided"]
      keyed.settings.has_key?(:token_provider).should be_false
    end
  end

  it "refuses a child Authorization header" do
    parent = Elasticsearch::API::Client.new({:token_provider => SequenceProvider.new(["t"])})
    expect_raises(ArgumentError, /Authorization entry/) { parent.with_options(headers: {"Authorization" => "Basic x"}) }
  end

  it "keeps the token out of inspect, settings, logs and errors" do
    secret = "very-secret-token"
    with_server(401) do |port, _|
      provider = SequenceProvider.new([secret])
      client = client_for(port, provider)
      logs = Log::MemoryBackend.new
      Log.builder.bind("elasticsearch", :trace, logs)
      begin
        error = expect_raises(Elasticsearch::AuthenticationError) { client.perform_request("GET", "") }
        "#{error.message} #{error.inspect_with_backtrace}".should_not contain(secret)
        # Log entries may be dispatched asynchronously.
        sleep 50.milliseconds
      ensure
        Log.builder.unbind("elasticsearch", :trace, logs)
      end
      logs.entries.should_not be_empty
      logs.entries.each { |entry| "#{entry.message} #{entry.data} #{entry.exception}".should_not contain(secret) }
      pretty = {client, client.cat, client.config, client.settings, provider}.map(&.pretty_inspect).join
      {pretty, client.inspect, client.to_s, provider.inspect, provider.to_s, client.settings.to_s}.each do |text|
        text.should_not contain(secret)
      end
      client.settings[:token_provider].should eq "SequenceProvider"
    end
  end
end
