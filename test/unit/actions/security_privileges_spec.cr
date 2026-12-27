require "../support/fake_transport"

private def expect_request(client, method, path, params = {} of String => String)
  request = client.recorder.last
  {request.method, request.path, request.params}.should eq({method, path, params})
end

describe "Security: application privileges and cache clearing" do
  client = Elasticsearch::Test::FakeClient.new
  refresh = {"refresh" => "wait_for"}

  it "puts, gets and deletes application privileges" do
    client.security.put_privileges({:body => {"app" => {"read" => {"actions" => ["data:read/*"]}}}, :refresh => "wait_for"})
    expect_request(client, "PUT", "_security/privilege", refresh)
    client.recorder.last.body.should eq(%({"app":{"read":{"actions":["data:read/*"]}}}))

    client.security.get_privileges
    expect_request(client, "GET", "_security/privilege")
    client.security.get_privileges({:application => "a/b ?#%"})
    expect_request(client, "GET", "_security/privilege/a%2Fb%20%3F%23%25")
    client.security.get_privileges({:application => "app", :name => "read,w/rite"})
    expect_request(client, "GET", "_security/privilege/app/read,w%2Frite")
    client.security.get_privileges({:application => "app-*"})
    expect_request(client, "GET", "_security/privilege/app-*")

    client.security.delete_privileges({:application => "app", :name => ["read", "write"], :refresh => "wait_for"})
    expect_request(client, "DELETE", "_security/privilege/app/read,write", refresh)
  end

  {% for api in [{"clear_cached_privileges", "application", "privilege"},
                 {"clear_cached_realms", "realms", "realm"},
                 {"clear_cached_roles", "name", "role"},
                 {"clear_api_key_cache", "ids", "api_key"}] %}
    it "{{api[0].id}} takes a String or an Array and keeps the wildcard" do
      client.security.{{api[0].id}}({:{{api[1].id}} => ["a/b", "c"]})
      expect_request(client, "POST", "_security/{{api[2].id}}/a%2Fb,c/_clear_cache")
      client.security.{{api[0].id}}({:{{api[1].id}} => "*"})
      expect_request(client, "POST", "_security/{{api[2].id}}/*/_clear_cache")
    end

    it "{{api[0].id}} rejects a missing, blank or dot value without sending a request" do
      sent = client.recorder.requests.size

      expect_raises(ArgumentError) { client.security.{{api[0].id}} }
      expect_raises(ArgumentError) { client.security.{{api[0].id}}({:{{api[1].id}} => ""}) }
      expect_raises(ArgumentError) { client.security.{{api[0].id}}({:{{api[1].id}} => [] of String}) }
      expect_raises(ArgumentError) { client.security.{{api[0].id}}({:{{api[1].id}} => ["a", " "]}) }
      expect_raises(ArgumentError) { client.security.{{api[0].id}}({:{{api[1].id}} => ".."}) }

      client.recorder.requests.size.should eq(sent)
    end
  {% end %}

  it "passes usernames to clear_cached_realms" do
    client.security.clear_cached_realms({:realms => "native1", :usernames => ["jdoe", "asmith"]})
    expect_request(client, "POST", "_security/realm/native1/_clear_cache", {"usernames" => "jdoe,asmith"})
  end

  it "rejects missing or unsupported privilege arguments without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.put_privileges }
    expect_raises(ArgumentError) { client.security.get_privileges({:name => "read"}) }
    expect_raises(ArgumentError) { client.security.get_privileges({:application => ""}) }
    expect_raises(ArgumentError) { client.security.get_privileges({:application => "app", :name => [] of String}) }
    ["app,other", ["app", "other"], ["app"]].each do |application|
      expect_raises(ArgumentError) { client.security.get_privileges({:application => application}) }
      expect_raises(ArgumentError) { client.security.delete_privileges({:application => application, :name => "read"}) }
    end
    expect_raises(ArgumentError) { client.security.delete_privileges({:application => "app"}) }
    expect_raises(ArgumentError) { client.security.delete_privileges({:name => "read"}) }
    expect_raises(ArgumentError) { client.security.clear_cached_roles({:name => "a", :refresh => "true"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
