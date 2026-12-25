require "../support/fake_transport"

# Request construction for data stream options/settings/mappings and remove_block.
describe "Data stream options, settings, mappings and remove_block (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "builds GET, PUT and DELETE /_data_stream/<name>/_options" do
    client.indices.get_data_stream_options({:name => "my-stream", :expand_wildcards => "all"})
    r = client.recorder.last
    {r.method, r.path, r.body}.should eq({"GET", "_data_stream/my-stream/_options", nil})
    r.params.should eq({"expand_wildcards" => "all"})

    client.indices.put_data_stream_options({:name => ["a", "b"], :body => {"failure_store" => {"enabled" => true}}, :timeout => "5s"})
    r = client.recorder.last
    {r.method, r.path}.should eq({"PUT", "_data_stream/a,b/_options"})
    r.params.should eq({"timeout" => "5s"})
    r.body.should eq %({"failure_store":{"enabled":true}})

    client.indices.delete_data_stream_options({:name => "my-stream", :master_timeout => "5s"})
    r = client.recorder.last
    {r.method, r.path, r.body}.should eq({"DELETE", "_data_stream/my-stream/_options", nil})
    r.params.should eq({"master_timeout" => "5s"})
  end

  it "builds GET and PUT /_data_stream/<name>/_settings" do
    client.indices.get_data_stream_settings({:name => "my-stream"})
    r = client.recorder.last
    {r.method, r.path, r.body}.should eq({"GET", "_data_stream/my-stream/_settings", nil})

    client.indices.put_data_stream_settings({:name => "my-stream", :dry_run => true, :body => {"index.number_of_shards" => 2}})
    r = client.recorder.last
    {r.method, r.path}.should eq({"PUT", "_data_stream/my-stream/_settings"})
    r.params.should eq({"dry_run" => "true"})
    r.body.should eq %({"index.number_of_shards":2})
  end

  it "builds GET and PUT /_data_stream/<name>/_mappings" do
    client.indices.get_data_stream_mappings({:name => "my-stream"})
    r = client.recorder.last
    {r.method, r.path, r.body}.should eq({"GET", "_data_stream/my-stream/_mappings", nil})

    client.indices.put_data_stream_mappings({:name => "my-stream", :dry_run => true, :body => {"properties" => {} of String => String}})
    r = client.recorder.last
    {r.method, r.path}.should eq({"PUT", "_data_stream/my-stream/_mappings"})
    r.params.should eq({"dry_run" => "true"})
    r.body.should eq %({"properties":{}})
  end

  it "builds DELETE /<index>/_block/<block>" do
    client.indices.remove_block({:index => ["a", "b"], :block => "write", :timeout => "5s"})
    r = client.recorder.last
    {r.method, r.path, r.body}.should eq({"DELETE", "a,b/_block/write", nil})
    r.params.should eq({"timeout" => "5s"})
  end

  it "rejects missing or unsafe arguments without sending a request" do
    ["", "a/b", ".."].each do |bad|
      expect_raises(ArgumentError) { client.indices.get_data_stream_options({:name => bad}) }
      expect_raises(ArgumentError) { client.indices.delete_data_stream_options({:name => bad}) }
      expect_raises(ArgumentError) { client.indices.get_data_stream_settings({:name => bad}) }
      expect_raises(ArgumentError) { client.indices.get_data_stream_mappings({:name => bad}) }
    end
    expect_raises(ArgumentError) { client.indices.put_data_stream_options({:name => "a"}) }
    expect_raises(ArgumentError) { client.indices.put_data_stream_settings({:name => "a"}) }
    expect_raises(ArgumentError) { client.indices.put_data_stream_mappings({:name => "a"}) }
    expect_raises(ArgumentError) { client.indices.remove_block({:index => "a"}) }
    expect_raises(ArgumentError) { client.indices.remove_block({:index => "*", :block => "write"}) }
    expect_raises(ArgumentError) { client.indices.remove_block({:index => "a", :block => "wirte"}) }
    client.recorder.requests.should be_empty
  end
end
