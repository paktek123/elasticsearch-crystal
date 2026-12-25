require "../support/fake_transport"

describe "Ingest: processor_grok and geo_ip_stats" do
  it "sends GET _ingest/processor/grok" do
    client = Elasticsearch::Test::FakeClient.new
    client.ingest.processor_grok

    request = client.recorder.last
    request.method.should eq("GET")
    request.path.should eq("_ingest/processor/grok")
    request.params.should be_empty
    request.body.should be_nil
  end

  it "sends GET _ingest/geoip/stats" do
    client = Elasticsearch::Test::FakeClient.new
    client.ingest.geo_ip_stats

    request = client.recorder.last
    request.method.should eq("GET")
    request.path.should eq("_ingest/geoip/stats")
    request.params.should be_empty
    request.body.should be_nil
  end
end

describe "Simulate: ingest" do
  body = {"docs" => [{"_source" => {"a" => "b"}}]}

  it "sends POST _ingest/_simulate with the body" do
    client = Elasticsearch::Test::FakeClient.new
    client.simulate.ingest({:body => body})

    request = client.recorder.last
    request.method.should eq("POST")
    request.path.should eq("_ingest/_simulate")
    request.params.should be_empty
    request.body.should eq(body.to_json)
  end

  it "puts an encoded index in the path and sends pipeline and merge_type" do
    client = Elasticsearch::Test::FakeClient.new
    client.simulate.ingest({:index => "a/b", :pipeline => "p", :merge_type => "template", :body => body})

    request = client.recorder.last
    request.path.should eq("_ingest/a%2Fb/_simulate")
    request.params.should eq({"pipeline" => "p", "merge_type" => "template"})
  end

  it "raises without a request for a missing body, a dot index or an unknown param" do
    client = Elasticsearch::Test::FakeClient.new

    expect_raises(ArgumentError, "body") { client.simulate.ingest }
    expect_raises(ArgumentError, "index") { client.simulate.ingest({:index => "..", :body => body}) }
    expect_raises(ArgumentError, "verbose") { client.simulate.ingest({:body => body, :verbose => true}) }
    client.recorder.requests.should be_empty
  end
end
