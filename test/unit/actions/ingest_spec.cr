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

{% for kind in ["geoip", "ip_location"] %}
  describe "Ingest: {{kind.id}} databases" do
    base = "_ingest/{{kind.id}}/database"
    body = {"name" => "GeoLite2-City", "maxmind" => {"account_id" => "example"}}

    it "sends PUT with the encoded id, params and body" do
      client = Elasticsearch::Test::FakeClient.new
      client.ingest.put_{{kind.id}}_database({:id => "a/b ?", :master_timeout => "1m", :timeout => "30s", :body => body})

      request = client.recorder.last
      request.method.should eq("PUT")
      request.path.should eq("#{base}/a%2Fb%20%3F")
      request.params.should eq({"master_timeout" => "1m", "timeout" => "30s"})
      request.body.should eq(body.to_json)
    end

    it "sends GET for all, one or several configurations" do
      client = Elasticsearch::Test::FakeClient.new

      client.ingest.get_{{kind.id}}_database
      request = client.recorder.last
      request.method.should eq("GET")
      request.path.should eq(base)
      request.params.should be_empty
      request.body.should be_nil

      client.ingest.get_{{kind.id}}_database({:id => "a/b"})
      client.recorder.last.path.should eq("#{base}/a%2Fb")

      client.ingest.get_{{kind.id}}_database({:id => ["a", "b#c"]})
      client.recorder.last.path.should eq("#{base}/a,b%23c")
    end

    it "sends DELETE for one or several configurations" do
      client = Elasticsearch::Test::FakeClient.new

      client.ingest.delete_{{kind.id}}_database({:id => "a/b", :master_timeout => "1m", :timeout => "30s"})
      request = client.recorder.last
      request.method.should eq("DELETE")
      request.path.should eq("#{base}/a%2Fb")
      request.params.should eq({"master_timeout" => "1m", "timeout" => "30s"})
      request.body.should be_nil

      client.ingest.delete_{{kind.id}}_database({:id => ["a", "b"]})
      client.recorder.last.path.should eq("#{base}/a,b")
    end

    it "raises without a request for missing or invalid arguments" do
      client = Elasticsearch::Test::FakeClient.new

      expect_raises(ArgumentError, "id") { client.ingest.put_{{kind.id}}_database({:body => body}) }
      expect_raises(ArgumentError, "body") { client.ingest.put_{{kind.id}}_database({:id => "a"}) }
      expect_raises(ArgumentError, "id") { client.ingest.put_{{kind.id}}_database({:id => "", :body => body}) }
      expect_raises(ArgumentError, "id") { client.ingest.delete_{{kind.id}}_database }
      expect_raises(ArgumentError, "id") { client.ingest.delete_{{kind.id}}_database({:id => [] of String}) }
      expect_raises(ArgumentError) { client.ingest.delete_{{kind.id}}_database({:id => ".."}) }
      expect_raises(ArgumentError, "id") { client.ingest.get_{{kind.id}}_database({:id => ""}) }
      client.recorder.requests.should be_empty
    end
  end
{% end %}
