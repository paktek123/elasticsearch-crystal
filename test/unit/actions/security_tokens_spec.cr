require "../support/fake_transport"

private def expect_request(client, method, path, body = nil, params = {} of String => String)
  request = client.recorder.last
  {request.method, request.path, request.body, request.params}.should eq({method, path, body, params})
end

describe "Security: tokens, service accounts and cross-cluster API keys" do
  client = Elasticsearch::Test::FakeClient.new
  account = "_security/service/elastic/fleet-server"
  refresh = {"refresh" => "wait_for"}

  it "gets and invalidates tokens" do
    client.security.get_token({:body => {"grant_type" => "client_credentials"}})
    expect_request(client, "POST", "_security/oauth2/token", %({"grant_type":"client_credentials"}))
    client.security.invalidate_token({:body => {"token" => "t"}})
    expect_request(client, "DELETE", "_security/oauth2/token", %({"token":"t"}))
  end

  it "rejects blank selectors when invalidating tokens" do
    sent = client.recorder.requests.size
    bodies = [
      {"realm_name" => "native1", "username" => ""},
      {"token" => "", "username" => "bob"},
      {"refresh_token" => " ", "username" => "bob"},
      {"realm_name" => nil, "username" => "bob"},
      {:realm_name => "native1", :username => ""},
      {realm_name: "native1", username: nil},
      JSON.parse(%({"realm_name":"native1","username":""})),
      JSON.parse(%({"token":null,"username":"bob"})),
      JSON.parse("null"),
      nil,
    ]
    bodies.each do |body|
      expect_raises(ArgumentError) { client.security.invalidate_token({:body => body}) }
    end
    client.recorder.requests.size.should eq(sent)
  end

  it "sends non-blank selectors in any body type" do
    expected = %({"realm_name":"native1","username":"bob"})
    [
      {:realm_name => "native1", :username => "bob"},
      {realm_name: "native1", username: "bob"},
      JSON.parse(expected),
    ].each do |body|
      client.security.invalidate_token({:body => body})
      expect_request(client, "DELETE", "_security/oauth2/token", expected)
    end
  end

  it "does not modify the caller's arguments when updating API keys" do
    cross_cluster = {:id => "a", :body => {"k" => "v"}}
    2.times do
      client.security.update_cross_cluster_api_key(cross_cluster)
      expect_request(client, "PUT", "_security/cross_cluster/api_key/a", %({"k":"v"}))
    end
    api_key = {:id => "a", :body => {"k" => "v"}}
    2.times do
      client.security.update_api_key(api_key)
      expect_request(client, "PUT", "_security/api_key/a", %({"k":"v"}))
    end
    cross_cluster[:id].should eq("a")
    api_key[:id].should eq("a")
  end

  it "gets service accounts and credentials" do
    client.security.get_service_accounts
    expect_request(client, "GET", "_security/service")
    client.security.get_service_accounts({:namespace => "elastic", :type => "built_in"})
    expect_request(client, "GET", "_security/service/elastic", params: {"type" => "built_in"})
    client.security.get_service_accounts({:namespace => "elastic", :service => "fleet-server"})
    expect_request(client, "GET", account)
    client.security.get_service_credentials({:namespace => "elastic", :service => "fleet-server"})
    expect_request(client, "GET", "#{account}/credential")
  end

  it "puts and deletes user-managed service accounts" do
    args = {:namespace => "my-app", :service => "worker", :body => {"roles" => ["reader"]}, :refresh => "wait_for"}
    2.times do
      client.security.put_user_managed_service_account(args)
      expect_request(client, "PUT", "_security/service/my-app/worker", %({"roles":["reader"]}), refresh)
    end
    client.security.delete_user_managed_service_account({:namespace => "a b", :service => "c/d"})
    expect_request(client, "DELETE", "_security/service/a%20b/c%2Fd")
    client.security.delete_user_managed_service_account({:namespace => "my-app", :service => "worker", :force => true, :refresh => "wait_for"})
    expect_request(client, "DELETE", "_security/service/my-app/worker", params: {"force" => "true", "refresh" => "wait_for"})
  end

  it "filters service accounts by type and includes profile UIDs" do
    client.security.get_service_accounts({:type => "built_in,user_managed", :with_profile_uid => true})
    expect_request(client, "GET", "_security/service", params: {"type" => "built_in,user_managed", "with_profile_uid" => "true"})
  end

  it "creates, clears and deletes service tokens" do
    client.security.create_service_token({:namespace => "elastic", :service => "fleet-server"})
    expect_request(client, "POST", "#{account}/credential/token")
    client.security.create_service_token({:namespace => "elastic", :service => "fleet-server", :name => "a b/c", :refresh => "wait_for"})
    expect_request(client, "PUT", "#{account}/credential/token/a%20b%2Fc", params: refresh)
    client.recorder.last.retry.should be_false
    client.security.clear_cached_service_tokens({:namespace => "elastic", :service => "fleet-server", :name => ["a/b", "c"]})
    expect_request(client, "POST", "#{account}/credential/token/a%2Fb,c/_clear_cache")
    client.security.clear_cached_service_tokens({:namespace => "elastic", :service => "fleet-server", :name => "*"})
    expect_request(client, "POST", "#{account}/credential/token/*/_clear_cache")
    client.security.delete_service_token({:namespace => "elastic", :service => "fleet-server", :name => "a", :refresh => "wait_for"})
    expect_request(client, "DELETE", "#{account}/credential/token/a", params: refresh)
  end

  it "creates and updates cross-cluster API keys" do
    client.security.create_cross_cluster_api_key({:body => {"name" => "k"}})
    expect_request(client, "POST", "_security/cross_cluster/api_key", %({"name":"k"}))
    client.security.update_cross_cluster_api_key({:id => "a/b", :body => {"k" => "v"}})
    expect_request(client, "PUT", "_security/cross_cluster/api_key/a%2Fb", %({"k":"v"}))
  end

  it "rejects missing or unsafe arguments without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.get_token }
    expect_raises(ArgumentError) { client.security.invalidate_token }
    expect_raises(ArgumentError) { client.security.create_cross_cluster_api_key }
    expect_raises(ArgumentError) { client.security.update_cross_cluster_api_key({:body => "{}"}) }
    expect_raises(ArgumentError) { client.security.update_cross_cluster_api_key({:id => "a"}) }
    expect_raises(ArgumentError) { client.security.get_service_accounts({:service => "fleet-server"}) }
    expect_raises(ArgumentError) { client.security.get_service_accounts({:namespace => ".."}) }
    expect_raises(ArgumentError) { client.security.get_service_credentials({:namespace => "elastic"}) }
    expect_raises(ArgumentError) { client.security.create_service_token({:service => "fleet-server"}) }
    expect_raises(ArgumentError) { client.security.delete_service_token({:namespace => "elastic", :service => "fleet-server"}) }
    expect_raises(ArgumentError) { client.security.delete_service_token({:namespace => "elastic", :service => "fleet-server", :name => " "}) }
    expect_raises(ArgumentError) { client.security.clear_cached_service_tokens({:namespace => "elastic", :service => "fleet-server", :name => [] of String}) }

    body = {"roles" => ["reader"]}
    expect_raises(ArgumentError) { client.security.put_user_managed_service_account({:service => "worker", :body => body}) }
    expect_raises(ArgumentError) { client.security.put_user_managed_service_account({:namespace => "my-app", :body => body}) }
    expect_raises(ArgumentError) { client.security.put_user_managed_service_account({:namespace => "my-app", :service => "worker"}) }
    expect_raises(ArgumentError) { client.security.put_user_managed_service_account({:namespace => "..", :service => "worker", :body => body}) }
    expect_raises(ArgumentError) { client.security.delete_user_managed_service_account({:namespace => "my-app"}) }
    expect_raises(ArgumentError) { client.security.delete_user_managed_service_account({:namespace => "my-app", :service => ""}) }
    expect_raises(ArgumentError) { client.security.delete_user_managed_service_account({:namespace => "my-app", :service => "."}) }

    client.recorder.requests.size.should eq(sent)
  end
end
