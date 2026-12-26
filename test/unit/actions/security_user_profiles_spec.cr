require "../support/fake_transport"

private def expect_request(request, method, path, params = {} of String => String, body : String? = nil)
  request.method.should eq(method)
  request.path.should eq(path)
  request.params.should eq(params)
  request.body.to_s.should eq(body.to_s)
end

describe "Security: user profiles" do
  client = Elasticsearch::Test::FakeClient.new

  it "activates a profile" do
    client.security.activate_user_profile({:body => {"grant_type" => "password", "username" => "jdoe", "password" => "x"}})
    expect_request(client.recorder.last, "POST", "_security/profile/_activate",
      body: %({"grant_type":"password","username":"jdoe","password":"x"}))
  end

  it "gets one or several profiles, with a data filter" do
    client.security.get_user_profile({:uid => "u_1_0"})
    expect_request(client.recorder.last, "GET", "_security/profile/u_1_0")

    client.security.get_user_profile({:uid => ["u_1_0", "a/b"], :data => ["app1", "app2"]})
    expect_request(client.recorder.last, "GET", "_security/profile/u_1_0,a%2Fb", {"data" => "app1,app2"})
  end

  it "updates profile data" do
    client.security.update_user_profile_data({:uid => "a/b", :if_seq_no => 3, :if_primary_term => 1, :refresh => "false", :body => {"labels" => {"k" => "v"}}})
    expect_request(client.recorder.last, "PUT", "_security/profile/a%2Fb/_data",
      {"if_seq_no" => "3", "if_primary_term" => "1", "refresh" => "false"}, %({"labels":{"k":"v"}}))
  end

  it "suggests profiles with and without a body" do
    client.security.suggest_user_profiles
    expect_request(client.recorder.last, "GET", "_security/profile/_suggest")

    client.security.suggest_user_profiles({:data => "*"})
    expect_request(client.recorder.last, "GET", "_security/profile/_suggest", {"data" => "*"})

    client.security.suggest_user_profiles({:body => {"name" => "jd"}})
    expect_request(client.recorder.last, "POST", "_security/profile/_suggest", body: %({"name":"jd"}))
  end

  it "checks the privileges of profiles" do
    client.security.has_privileges_user_profile({:body => {"uids" => ["u_1_0"]}})
    expect_request(client.recorder.last, "POST", "_security/profile/_has_privileges", body: %({"uids":["u_1_0"]}))
  end

  it "enables and disables a profile" do
    client.security.enable_user_profile({:uid => "u_1_0", :refresh => "true"})
    expect_request(client.recorder.last, "PUT", "_security/profile/u_1_0/_enable", {"refresh" => "true"})

    client.security.disable_user_profile({:uid => "u_1_0"})
    expect_request(client.recorder.last, "PUT", "_security/profile/u_1_0/_disable")
  end

  it "rejects missing or unsafe arguments without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.activate_user_profile }
    expect_raises(ArgumentError) { client.security.has_privileges_user_profile }
    expect_raises(ArgumentError) { client.security.get_user_profile }
    expect_raises(ArgumentError) { client.security.get_user_profile({:uid => ""}) }
    expect_raises(ArgumentError) { client.security.get_user_profile({:uid => "*"}) }
    expect_raises(ArgumentError) { client.security.update_user_profile_data({:body => "{}"}) }
    expect_raises(ArgumentError) { client.security.update_user_profile_data({:uid => "u_1_0"}) }
    expect_raises(ArgumentError) { client.security.enable_user_profile }
    expect_raises(ArgumentError) { client.security.disable_user_profile({:uid => ".."}) }
    expect_raises(ArgumentError) { client.security.disable_user_profile({:uid => "u_1_0", :bogus => "1"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
