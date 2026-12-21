require "../support/fake_transport"

# Request construction for the data stream lifecycle APIs (no cluster needed).
describe "Data stream lifecycle (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put uses PUT /_data_stream/<name>/_lifecycle with the body" do
    client.indices.put_data_lifecycle({:name => "my-stream", :body => {"data_retention" => "7d"}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_data_stream/my-stream/_lifecycle"
    r.body.should eq %({"data_retention":"7d"})
  end

  it "put defaults to an empty JSON body" do
    client.indices.put_data_lifecycle({:name => "my-stream"})
    client.recorder.last.body.should eq "{}"
  end

  it "get uses GET /_data_stream/<name>/_lifecycle" do
    client.indices.get_data_lifecycle({:name => "my-stream"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_data_stream/my-stream/_lifecycle"
    r.body.should be_nil
  end

  it "delete uses DELETE /_data_stream/<name>/_lifecycle" do
    client.indices.delete_data_lifecycle({:name => "my-stream"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_data_stream/my-stream/_lifecycle"
  end

  it "explain uses GET /<index>/_lifecycle/explain" do
    client.indices.explain_data_lifecycle({:index => ".ds-my-stream-000001"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq ".ds-my-stream-000001/_lifecycle/explain"
  end

  it "stats uses GET /_lifecycle/stats" do
    client.indices.get_data_lifecycle_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_lifecycle/stats"
  end

  it "joins Array names with commas" do
    client.indices.get_data_lifecycle({:name => ["a", "b"]})
    client.recorder.last.path.should eq "_data_stream/a,b/_lifecycle"
    client.indices.explain_data_lifecycle({:index => ["i1", "i2"]})
    client.recorder.last.path.should eq "i1,i2/_lifecycle/explain"
  end

  describe "rejects unusable names without sending a request" do
    ["", "   ", ",", "a,,b", "a/b", "logs#", "*#", "a?b", "a%2Fb", ".", ".."].each do |bad|
      it "name #{bad.inspect}" do
        expect_raises(ArgumentError) { client.indices.delete_data_lifecycle({:name => bad}) }
        expect_raises(ArgumentError) { client.indices.get_data_lifecycle({:name => bad}) }
        expect_raises(ArgumentError) { client.indices.put_data_lifecycle({:name => bad}) }
        expect_raises(ArgumentError) { client.indices.explain_data_lifecycle({:index => bad}) }
        client.recorder.requests.should be_empty
      end
    end

    it "empty array and missing arguments" do
      expect_raises(ArgumentError) { client.indices.get_data_lifecycle({:name => [] of String}) }
      expect_raises(ArgumentError) { client.indices.delete_data_lifecycle }
      expect_raises(ArgumentError) { client.indices.explain_data_lifecycle }
      client.recorder.requests.should be_empty
    end
  end
end
