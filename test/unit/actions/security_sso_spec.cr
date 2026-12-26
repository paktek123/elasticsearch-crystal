require "../support/fake_transport"

private def expect_request(client, method, path, body = nil)
  request = client.recorder.last
  {request.method, request.path, request.body, request.params}.should eq({method, path, body, {} of String => String})
end

describe "Security: SAML and OpenID Connect" do
  client = Elasticsearch::Test::FakeClient.new

  it "sends the SAML requests" do
    client.security.saml_prepare_authentication({:body => {"realm" => "saml1", "relay_state" => "s"}})
    expect_request(client, "POST", "_security/saml/prepare", %({"realm":"saml1","relay_state":"s"}))
    client.security.saml_authenticate({:body => {"content" => "PHNhbWw+", "ids" => ["id-1"]}})
    expect_request(client, "POST", "_security/saml/authenticate", %({"content":"PHNhbWw+","ids":["id-1"]}))
    client.security.saml_logout({:body => {"token" => "t", "refresh_token" => "r"}})
    expect_request(client, "POST", "_security/saml/logout", %({"token":"t","refresh_token":"r"}))
    client.security.saml_invalidate({:body => {"query_string" => "SAMLRequest=a", "realm" => "saml1"}})
    expect_request(client, "POST", "_security/saml/invalidate", %({"query_string":"SAMLRequest=a","realm":"saml1"}))
    client.security.saml_complete_logout({:body => {"realm" => "saml1", "ids" => ["id-1"], "content" => "x"}})
    expect_request(client, "POST", "_security/saml/complete_logout", %({"realm":"saml1","ids":["id-1"],"content":"x"}))
  end

  it "gets the Service Provider metadata, escaping the realm name" do
    client.security.saml_service_provider_metadata({:realm_name => "a/b c"})
    expect_request(client, "GET", "_security/saml/metadata/a%2Fb%20c")
  end

  it "requires a usable realm name" do
    expect_raises(ArgumentError) { client.security.saml_service_provider_metadata }
    ["", " ", ".", ".."].each do |name|
      expect_raises(ArgumentError) { client.security.saml_service_provider_metadata({:realm_name => name}) }
    end
  end

  it "sends the OpenID Connect requests" do
    client.security.oidc_prepare_authentication({:body => {"realm" => "oidc1"}})
    expect_request(client, "POST", "_security/oidc/prepare", %({"realm":"oidc1"}))
    client.security.oidc_authenticate({:body => {"redirect_uri" => "https://app/cb?code=c", "state" => "s", "nonce" => "n"}})
    expect_request(client, "POST", "_security/oidc/authenticate", %({"redirect_uri":"https://app/cb?code=c","state":"s","nonce":"n"}))
    client.security.oidc_logout({:body => {"token" => "t"}})
    expect_request(client, "POST", "_security/oidc/logout", %({"token":"t"}))
  end

  it "requires a body for every POST" do
    sent = client.recorder.requests.size
    expect_raises(ArgumentError) { client.security.saml_prepare_authentication }
    expect_raises(ArgumentError) { client.security.saml_authenticate }
    expect_raises(ArgumentError) { client.security.saml_logout }
    expect_raises(ArgumentError) { client.security.saml_invalidate }
    expect_raises(ArgumentError) { client.security.saml_complete_logout }
    expect_raises(ArgumentError) { client.security.oidc_prepare_authentication }
    expect_raises(ArgumentError) { client.security.oidc_authenticate }
    expect_raises(ArgumentError) { client.security.oidc_logout }
    client.recorder.requests.size.should eq(sent)
  end
end
