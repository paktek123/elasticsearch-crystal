require "../support/fake_transport"

# Logstash and SSL request construction: method, path and body, no cluster needed.
describe "Logstash and SSL (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_pipeline sends PUT with the pipeline as body" do
    client.logstash.put_pipeline({:id => "p1", :body => {"pipeline" => "input {}"}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_logstash/pipeline/p1"
    r.params.empty?.should be_true
    r.body.should eq %({"pipeline":"input {}"})
  end

  it "get_pipeline gets one, several, or all pipelines" do
    client.logstash.get_pipeline({:id => "p1"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_logstash/pipeline/p1"
    r.params.empty?.should be_true

    client.logstash.get_pipeline({:id => "p1,p2"})
    client.recorder.last.path.should eq "_logstash/pipeline/p1,p2"
    client.logstash.get_pipeline({:id => ["p1", "p2"]})
    client.recorder.last.path.should eq "_logstash/pipeline/p1,p2"

    client.logstash.get_pipeline
    client.recorder.last.path.should eq "_logstash/pipeline"
  end

  it "delete_pipeline sends DELETE" do
    client.logstash.delete_pipeline({:id => "p1"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_logstash/pipeline/p1"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "requires :id, and :body for put_pipeline, and rejects ids that change the path" do
    expect_raises(ArgumentError, "id") { client.logstash.put_pipeline({:body => "{}"}) }
    expect_raises(ArgumentError, "body") { client.logstash.put_pipeline({:id => "p1"}) }
    expect_raises(ArgumentError, "id") { client.logstash.delete_pipeline }
    ["", "..", "."].each do |id|
      expect_raises(ArgumentError) { client.logstash.put_pipeline({:id => id, :body => "{}"}) }
      expect_raises(ArgumentError) { client.logstash.get_pipeline({:id => id}) }
      expect_raises(ArgumentError) { client.logstash.delete_pipeline({:id => id}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "ssl.certificates sends GET _ssl/certificates" do
    client.ssl.certificates
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ssl/certificates"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.logstash.get_pipeline({:bogus => "1"}) }
    expect_raises(ArgumentError) { client.ssl.certificates({:bogus => "1"}) }
  end
end
