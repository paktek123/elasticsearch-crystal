require "http/server"
require "../spec_helper_base"

# Unit specs: a local HTTP::Server records the request. No Elasticsearch needed.
# This uses a real HTTP::Server instead of support/fake_transport.cr on purpose: the
# specs exercise the real transport (`perform_request`), including the final URL.
module ClusterAdminTestHelper
  LAST = [] of {String, String, String}

  def self.with_client(&)
    server = HTTP::Server.new do |ctx|
      LAST.clear
      LAST << {ctx.request.method, ctx.request.resource, ctx.request.body.try(&.gets_to_end) || ""}
      ctx.response.content_type = "application/json"
      ctx.response.print "{}"
    end
    address = server.bind_tcp "127.0.0.1", 0
    spawn { server.listen }
    Fiber.yield
    begin
      yield Elasticsearch::API::Client.new(Elasticsearch::API::Common::Settings{:host => "127.0.0.1", :port => address.port})
    ensure
      server.close
    end
  end
end

describe "Cluster and nodes admin APIs (request shape)" do
  it "post_voting_config_exclusions sends its params in the query string of the POST" do
    ClusterAdminTestHelper.with_client do |client|
      client.cluster.post_voting_config_exclusions({:node_names => "node-1", :timeout => "5s"})
      method, resource, _ = ClusterAdminTestHelper::LAST.first
      method.should eq "POST"
      resource.should start_with "/_cluster/voting_config_exclusions?"
      resource.should contain "node_names=node-1"
      resource.should contain "timeout=5s"
    end
  end

  it "reload_secure_settings sends :body only as the request body, never in the URL" do
    ClusterAdminTestHelper.with_client do |client|
      client.nodes.reload_secure_settings({:node_id => "n1", :body => {"secure_settings_password" => "x"}})
      method, resource, body = ClusterAdminTestHelper::LAST.first
      method.should eq "POST"
      resource.should eq "/_nodes/n1/reload_secure_settings"
      body.should eq %({"secure_settings_password":"x"})
    end
  end

  it "post_voting_config_exclusions requires exactly one of node_names / node_ids" do
    ClusterAdminTestHelper.with_client do |client|
      expect_raises(ArgumentError) { client.cluster.post_voting_config_exclusions }
      expect_raises(ArgumentError) { client.cluster.post_voting_config_exclusions({:node_names => "a", :node_ids => "b"}) }
    end
  end

  it "reload_secure_settings sends no body by default and keeps :timeout" do
    ClusterAdminTestHelper.with_client do |client|
      client.nodes.reload_secure_settings({:timeout => "10s"})
      method, resource, body = ClusterAdminTestHelper::LAST.first
      method.should eq "POST"
      resource.should eq "/_nodes/reload_secure_settings?timeout=10s"
      body.should eq ""
    end
  end

  it "reload_secure_settings and usage reject unsafe node_id and unknown metrics" do
    ClusterAdminTestHelper.with_client do |client|
      expect_raises(ArgumentError) { client.nodes.reload_secure_settings({:node_id => "x/../y"}) }
      expect_raises(ArgumentError) { client.nodes.usage({:node_id => "a?b"}) }
      expect_raises(ArgumentError) { client.nodes.usage({:metric => "bogus"}) }
      client.nodes.usage({:node_id => "_local", :metric => "rest_actions"})
      ClusterAdminTestHelper::LAST.first[1].should start_with "/_nodes/_local/usage/rest_actions"
    end
  end

  it "cluster.info reports the trimmed invalid target" do
    ClusterAdminTestHelper.with_client do |client|
      expect_raises(ArgumentError, "'foo'") { client.cluster.info({:target => "http, foo"}) }
    end
  end

  it "cluster.info builds the path from the trimmed targets" do
    ClusterAdminTestHelper.with_client do |client|
      client.cluster.info({:target => "http, ingest"})
      ClusterAdminTestHelper::LAST.first[1].should eq "/_info/http,ingest"
    end
  end
end
