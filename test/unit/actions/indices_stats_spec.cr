require "../support/fake_transport"

describe "Indices stats :metric (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "sends a single metric as the last path segment" do
    client.indices.stats({:index => "i", :metric => "docs"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "i/_stats/docs"
    r.params.should be_empty
    r.body.should be_nil
  end

  it "accepts an Array or a comma-separated String" do
    client.indices.stats({:index => "i", :metric => ["docs", "store"]})
    client.recorder.last.path.should eq "i/_stats/docs,store"

    client.indices.stats({:index => "i", :metric => "docs,store"})
    client.recorder.last.path.should eq "i/_stats/docs,store"
  end

  it "encodes the metric" do
    client.indices.stats({:index => "i", :metric => "a/b"})
    client.recorder.last.path.should eq "i/_stats/a%2Fb"
  end

  it "rejects a blank or dot metric without sending a request" do
    ["", " ", "..", nil].each do |metric|
      expect_raises(ArgumentError) { client.indices.stats({:index => "i", :metric => metric}) }
    end
    client.recorder.requests.should be_empty
  end

  it "leaves the path unchanged without :metric and does not change the arguments" do
    client.indices.stats({:index => "i"})
    client.recorder.last.path.should eq "i/_stats"

    arguments = {:index => "i", :metric => "docs"}
    client.indices.stats(arguments)
    arguments.should eq({:index => "i", :metric => "docs"})
  end
end
