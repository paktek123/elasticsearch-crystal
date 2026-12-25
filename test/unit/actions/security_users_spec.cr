require "../support/fake_transport"

private def expect_request(request, method, path, params = {} of String => String)
  request.method.should eq(method)
  request.path.should eq(path)
  request.params.should eq(params)
end

describe "Security: native users" do
  client = Elasticsearch::Test::FakeClient.new

  it "puts a user, keeping :username out of the query string" do
    client.security.put_user({:username => "j doe/?#", :refresh => "wait_for", :body => {"roles" => ["r"]}})
    request = client.recorder.last
    expect_request(request, "PUT", "_security/user/j%20doe%2F%3F%23", {"refresh" => "wait_for"})
    request.body.should eq(%({"roles":["r"]}))
  end

  it "gets all, one or several users" do
    client.security.get_user
    expect_request(client.recorder.last, "GET", "_security/user")

    client.security.get_user({:username => "jdoe", :with_profile_uid => true})
    expect_request(client.recorder.last, "GET", "_security/user/jdoe", {"with_profile_uid" => "true"})

    client.security.get_user({:username => ["a/b", "c"]})
    expect_request(client.recorder.last, "GET", "_security/user/a%2Fb,c")
  end

  it "deletes, enables and disables a user" do
    args = {:username => "jdoe", :refresh => "false"}
    params = {"refresh" => "false"}

    client.security.delete_user(args.dup)
    expect_request(client.recorder.last, "DELETE", "_security/user/jdoe", params)

    client.security.enable_user(args.dup)
    expect_request(client.recorder.last, "PUT", "_security/user/jdoe/_enable", params)

    client.security.disable_user(args.dup)
    expect_request(client.recorder.last, "PUT", "_security/user/jdoe/_disable", params)
  end

  it "changes the password of a named user or the current one" do
    client.security.change_password({:username => "jdoe", :refresh => "true", :body => {"password" => "x"}})
    expect_request(client.recorder.last, "PUT", "_security/user/jdoe/_password", {"refresh" => "true"})
    client.recorder.last.body.should eq(%({"password":"x"}))

    client.security.change_password({:body => {"password" => "x"}})
    expect_request(client.recorder.last, "PUT", "_security/user/_password")
  end

  it "rejects missing or unsafe arguments without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.put_user({:body => "{}"}) }
    expect_raises(ArgumentError) { client.security.put_user({:username => "jdoe"}) }
    expect_raises(ArgumentError) { client.security.delete_user }
    expect_raises(ArgumentError) { client.security.enable_user }
    expect_raises(ArgumentError) { client.security.disable_user({:username => ".."}) }
    expect_raises(ArgumentError) { client.security.get_user({:username => ""}) }
    expect_raises(ArgumentError) { client.security.change_password({:username => "jdoe"}) }
    expect_raises(ArgumentError) { client.security.change_password({:username => " ", :body => "{}"}) }
    expect_raises(ArgumentError) { client.security.delete_user({:username => "jdoe", :bogus => "1"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
