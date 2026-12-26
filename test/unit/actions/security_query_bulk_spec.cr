require "../support/fake_transport"

private def expect_request(client, method, path, body, params = {} of String => String)
  request = client.recorder.last
  {request.method, request.path, request.params, request.body}.should eq({method, path, params, body})
end

describe "Security: query and bulk role APIs" do
  client = Elasticsearch::Test::FakeClient.new
  refresh = {"refresh" => "wait_for"}

  {% for kind in %w(user role) %}
    it "queries {{kind.id}}s with GET, or POST when given a body" do
      client.security.query_{{kind.id}}
      expect_request(client, "GET", "_security/_query/{{kind.id}}", nil)

      client.security.query_{{kind.id}}({:body => {"size" => 1}})
      expect_request(client, "POST", "_security/_query/{{kind.id}}", %({"size":1}))
    end
  {% end %}

  it "passes with_profile_uid to query_user" do
    client.security.query_user({:with_profile_uid => true})
    expect_request(client, "GET", "_security/_query/user", nil, {"with_profile_uid" => "true"})
  end

  it "bulk puts roles" do
    client.security.bulk_put_role({:refresh => "wait_for", :body => {"roles" => {"a" => {"cluster" => ["monitor"]}}}})
    expect_request(client, "POST", "_security/role", %({"roles":{"a":{"cluster":["monitor"]}}}), refresh)
  end

  it "bulk deletes roles with a DELETE body" do
    client.security.bulk_delete_role({:refresh => "wait_for", :body => {"names" => ["a", "b"]}})
    expect_request(client, "DELETE", "_security/role", %({"names":["a","b"]}), refresh)
  end

  it "rejects a missing body or unknown params without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.bulk_put_role }
    expect_raises(ArgumentError) { client.security.bulk_delete_role({:refresh => "true"}) }
    expect_raises(ArgumentError) { client.security.query_role({:with_profile_uid => true}) }
    expect_raises(ArgumentError) { client.security.query_user({:refresh => "true"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
