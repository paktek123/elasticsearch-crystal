require "../support/fake_transport"

private def expect_request(client, method, path, params = {} of String => String, body = nil)
  request = client.recorder.last
  {request.method, request.path, request.params, request.body}.should eq({method, path, params, body})
end

describe "Security: settings and stats" do
  client = Elasticsearch::Test::FakeClient.new

  it "gets the security index settings" do
    client.security.get_settings
    expect_request(client, "GET", "_security/settings")
    client.security.get_settings({:master_timeout => "10s"})
    expect_request(client, "GET", "_security/settings", {"master_timeout" => "10s"})
  end

  it "updates the security index settings" do
    settings = {"security" => {"index.auto_expand_replicas" => "0-all"}}
    client.security.update_settings({:master_timeout => "10s", :timeout => "20s", :body => settings})
    expect_request(client, "PUT", "_security/settings", {"master_timeout" => "10s", "timeout" => "20s"}, settings.to_json)
  end

  it "gets security stats" do
    client.security.get_stats
    expect_request(client, "GET", "_security/stats")
  end

  it "rejects a missing body or an unknown parameter without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.update_settings }
    expect_raises(ArgumentError) { client.security.get_settings({:timeout => "1s"}) }
    expect_raises(ArgumentError) { client.security.get_stats({:master_timeout => "1s"}) }

    client.recorder.requests.size.should eq sent
  end
end
