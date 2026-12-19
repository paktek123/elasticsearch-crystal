require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records the request it receives. No Elasticsearch needed.
module SecurityApiKeysTestHelper
  RECORDED = [] of {String, String, String}

  def self.with_server(&)
    server = HTTP::Server.new do |ctx|
      RECORDED.clear
      RECORDED << {ctx.request.method, ctx.request.resource, ctx.request.body.try(&.gets_to_end) || ""}
      ctx.response.content_type = "application/json"
      ctx.response.print "{}"
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    begin
      yield Elasticsearch::API::Security::SecurityClient.new(Elasticsearch::API::Common::Settings{:host => "127.0.0.1", :port => address.port})
    ensure
      server.close
    end
  end
end

describe "Security API keys request shape" do
  it "create_api_key POSTs the body and sends refresh as a query param" do
    SecurityApiKeysTestHelper.with_server do |client|
      client.create_api_key({:refresh => "true", :body => {"name" => "k"}})
      SecurityApiKeysTestHelper::RECORDED.last.should eq({"POST", "/_security/api_key?refresh=true", %({"name":"k"})})
    end
  end

  it "invalidate_api_key DELETEs with a JSON body and no body in the URL" do
    SecurityApiKeysTestHelper.with_server do |client|
      client.invalidate_api_key({:body => {"ids" => ["abc"]}})
      SecurityApiKeysTestHelper::RECORDED.last.should eq({"DELETE", "/_security/api_key", %({"ids":["abc"]})})
    end
  end

  it "update_api_key PUTs to the id path with no query params" do
    SecurityApiKeysTestHelper.with_server do |client|
      client.update_api_key({:id => "abc", :body => {"metadata" => {"k" => "v"}}})
      SecurityApiKeysTestHelper::RECORDED.last.should eq({"PUT", "/_security/api_key/abc", %({"metadata":{"k":"v"}})})
    end
  end

  it "update_api_key percent-encodes the id" do
    SecurityApiKeysTestHelper.with_server do |client|
      client.update_api_key({:id => "a/b?c", :body => {} of String => String})
      SecurityApiKeysTestHelper::RECORDED.last[1].should eq "/_security/api_key/a%2Fb%3Fc"
    end
  end

  it "update_api_key rejects blank ids and the refresh param" do
    SecurityApiKeysTestHelper.with_server do |client|
      expect_raises(ArgumentError) { client.update_api_key({:id => " ", :body => {} of String => String}) }
      expect_raises(ArgumentError) { client.update_api_key({:id => "abc", :refresh => "true"}) }
    end
  end

  it "get_api_key sends with_profile_uid" do
    SecurityApiKeysTestHelper.with_server do |client|
      client.get_api_key({:id => "abc", :with_profile_uid => "true"})
      SecurityApiKeysTestHelper::RECORDED.last[1].should eq "/_security/api_key?id=abc&with_profile_uid=true"
    end
  end
end
