require "../support/fake_transport"

# Dangling indices and resolve_cluster request construction, no cluster needed.
describe "Dangling indices and resolve_cluster (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "list_dangling_indices sends GET without params or body" do
    client.dangling_indices.list_dangling_indices
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_dangling"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "import_dangling_index and delete_dangling_index send the uuid in the path and the flags as params" do
    args = {:index_uuid => "a/b", :accept_data_loss => true, :master_timeout => "10s", :timeout => "20s"}
    client.dangling_indices.import_dangling_index(args)
    client.dangling_indices.delete_dangling_index(args)
    client.recorder.requests.map(&.method).should eq ["POST", "DELETE"]
    client.recorder.requests.each do |r|
      r.path.should eq "_dangling/a%2Fb"
      r.params.should eq({"accept_data_loss" => "true", "master_timeout" => "10s", "timeout" => "20s"})
      r.body.should be_nil
    end
    args.has_key?(:index_uuid).should be_true
  end

  it "rejects a missing uuid or accept_data_loss without sending a request" do
    expect_raises(ArgumentError) { client.dangling_indices.import_dangling_index({:accept_data_loss => true}) }
    expect_raises(ArgumentError) { client.dangling_indices.delete_dangling_index({:index_uuid => "", :accept_data_loss => true}) }
    expect_raises(ArgumentError) { client.dangling_indices.import_dangling_index({:index_uuid => "u"}) }
    expect_raises(ArgumentError) { client.dangling_indices.delete_dangling_index({:index_uuid => "u", :accept_data_loss => false}) }
    client.recorder.requests.should be_empty
  end

  it "resolve_cluster sends GET with an optional name and the query params" do
    client.indices.resolve_cluster
    client.recorder.last.path.should eq "_resolve/cluster"
    client.recorder.last.params.should be_empty
    client.indices.resolve_cluster({:name => ["logs", "remote1:logs"], :ignore_unavailable => true,
                                    :allow_no_indices => false, :expand_wildcards => "open", :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_resolve/cluster/logs,remote1%3Alogs"
    r.params.should eq({"ignore_unavailable" => "true", "allow_no_indices" => "false", "expand_wildcards" => "open", "timeout" => "5s"})
    r.body.should be_nil
  end

  it "resolve_cluster sends both boolean values of ignore_throttled in the query string" do
    [true, false].each do |value|
      client.indices.resolve_cluster({:name => "logs", :ignore_throttled => value})
      r = client.recorder.last
      url = Elasticsearch::API::Common::Client.build_url(r.path, r.params)
      url.should eq "_resolve/cluster/logs?ignore_throttled=#{value}"
    end
  end

  it "resolve_cluster rejects a blank name" do
    expect_raises(ArgumentError) { client.indices.resolve_cluster({:name => ""}) }
    client.recorder.requests.should be_empty
  end
end
