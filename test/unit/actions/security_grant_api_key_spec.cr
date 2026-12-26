require "../support/fake_transport"

describe "Security: grant and bulk update API keys" do
  client = Elasticsearch::Test::FakeClient.new

  it "grant_api_key POSTs the body and sends refresh as a query param" do
    body = {"grant_type" => "access_token", "access_token" => "t", "api_key" => {"name" => "k"}}
    client.security.grant_api_key({:body => body, :refresh => "wait_for"})
    request = client.recorder.last
    {request.method, request.path, request.params, request.body}.should eq(
      {"POST", "_security/api_key/grant", {"refresh" => "wait_for"}, body.to_json})
  end

  it "bulk_update_api_keys POSTs the body with no query params" do
    body = {"ids" => ["a", "b"], "metadata" => {"k" => "v"}}
    client.security.bulk_update_api_keys({:body => body})
    request = client.recorder.last
    {request.method, request.path, request.params, request.body}.should eq(
      {"POST", "_security/api_key/_bulk_update", {} of String => String, body.to_json})
  end

  it "requires a body and rejects unsupported params" do
    sent = client.recorder.requests.size
    expect_raises(ArgumentError, "body") { client.security.grant_api_key }
    expect_raises(ArgumentError, "body") { client.security.bulk_update_api_keys }
    expect_raises(ArgumentError, "refresh") { client.security.bulk_update_api_keys({:body => "{}", :refresh => "true"}) }
    client.recorder.requests.size.should eq(sent)
  end
end
