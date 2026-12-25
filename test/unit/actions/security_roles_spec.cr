require "../support/fake_transport"

private def expect_request(client, method, path, params = {} of String => String)
  request = client.recorder.last
  {request.method, request.path, request.params}.should eq({method, path, params})
end

describe "Security: roles and privileges" do
  client = Elasticsearch::Test::FakeClient.new
  refresh = {"refresh" => "wait_for"}

  {% for kind in %w(role role_mapping) %}
    it "puts, gets and deletes a {{kind.id}}" do
      client.security.put_{{kind.id}}({:name => "a b/?#", :refresh => "wait_for", :body => {"k" => "v"}})
      expect_request(client, "PUT", "_security/{{kind.id}}/a%20b%2F%3F%23", refresh)
      client.recorder.last.body.should eq(%({"k":"v"}))

      client.security.get_{{kind.id}}
      expect_request(client, "GET", "_security/{{kind.id}}")
      client.security.get_{{kind.id}}({:name => ["a/b", "c"]})
      expect_request(client, "GET", "_security/{{kind.id}}/a%2Fb,c")

      client.security.delete_{{kind.id}}({:name => "a", :refresh => "wait_for"})
      expect_request(client, "DELETE", "_security/{{kind.id}}/a", refresh)
    end
  {% end %}

  it "passes include_implicit to get_role" do
    client.security.get_role({:name => "a", :include_implicit => true})
    expect_request(client, "GET", "_security/role/a", {"include_implicit" => "true"})
  end

  it "checks and lists privileges" do
    client.security.has_privileges({:body => {"cluster" => ["monitor"]}})
    expect_request(client, "POST", "_security/user/_has_privileges")
    client.recorder.last.body.should eq(%({"cluster":["monitor"]}))
    client.security.has_privileges({:user => "j/doe", :body => "{}"})
    expect_request(client, "POST", "_security/user/j%2Fdoe/_has_privileges")

    client.security.get_user_privileges
    expect_request(client, "GET", "_security/user/_privileges")
    client.security.get_builtin_privileges
    expect_request(client, "GET", "_security/privilege/_builtin")
  end

  it "rejects missing or unsafe arguments without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.put_role({:body => "{}"}) }
    expect_raises(ArgumentError) { client.security.put_role({:name => "a"}) }
    expect_raises(ArgumentError) { client.security.put_role_mapping({:name => " ", :body => "{}"}) }
    expect_raises(ArgumentError) { client.security.put_role_mapping({:name => "a"}) }
    expect_raises(ArgumentError) { client.security.delete_role }
    expect_raises(ArgumentError) { client.security.delete_role_mapping({:name => ".."}) }
    expect_raises(ArgumentError) { client.security.get_role({:name => ""}) }
    expect_raises(ArgumentError) { client.security.get_role_mapping({:name => [] of String}) }
    expect_raises(ArgumentError) { client.security.has_privileges }
    expect_raises(ArgumentError) { client.security.has_privileges({:user => "", :body => "{}"}) }
    expect_raises(ArgumentError) { client.security.get_builtin_privileges({:refresh => "true"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
