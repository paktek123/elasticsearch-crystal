require "../support/fake_transport"

private def expect_request(client, method, path, body = nil, params = {} of String => String)
  request = client.recorder.last
  {request.method, request.path, request.body, request.params}.should eq({method, path, body, params})
end

describe "Security: enrollment, PKI delegation and API key cloning" do
  client = Elasticsearch::Test::FakeClient.new

  it "enrolls a node and Kibana" do
    client.security.enroll_node
    expect_request(client, "GET", "_security/enroll/node")
    client.security.enroll_kibana
    expect_request(client, "GET", "_security/enroll/kibana")
  end

  it "delegates PKI authentication" do
    client.security.delegate_pki({:body => {"x509_certificate_chain" => ["MIIB"]}})
    expect_request(client, "POST", "_security/delegate_pki", %({"x509_certificate_chain":["MIIB"]}))
  end

  it "clones an API key" do
    client.security.clone_api_key({:body => {"api_key" => "k"}})
    expect_request(client, "POST", "_security/api_key/clone", %({"api_key":"k"}))
    client.security.clone_api_key({:body => {"api_key" => "k", "name" => "copy"}, :refresh => "wait_for"})
    expect_request(client, "POST", "_security/api_key/clone", %({"api_key":"k","name":"copy"}), {"refresh" => "wait_for"})
  end

  it "rejects a missing body or an unknown parameter without sending a request" do
    sent = client.recorder.requests.size

    expect_raises(ArgumentError) { client.security.delegate_pki }
    expect_raises(ArgumentError) { client.security.clone_api_key }
    expect_raises(ArgumentError) { client.security.enroll_node({:refresh => "true"}) }
    expect_raises(ArgumentError) { client.security.enroll_kibana({:refresh => "true"}) }
    expect_raises(ArgumentError) { client.security.delegate_pki({:body => "{}", :refresh => "true"}) }

    client.recorder.requests.size.should eq(sent)
  end
end
