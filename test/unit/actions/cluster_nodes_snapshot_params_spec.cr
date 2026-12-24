require "../support/fake_transport"

# Request construction for cluster, nodes, snapshot and tasks params, no cluster needed.
describe "Cluster, nodes, snapshot and tasks params (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "cluster.health sends the index in the path and the spec query params" do
    client.cluster.health({:index => "a,b", :expand_wildcards => "open", :wait_for_no_initializing_shards => true})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_cluster/health/a,b"
    r.params.should eq({"expand_wildcards" => "open", "wait_for_no_initializing_shards" => "true"})
    expect_raises(ArgumentError) { client.cluster.health({:wait_for_relocating_shards => 0}) }
  end

  it "cluster.allocation_explain sends query params without a body" do
    client.cluster.allocation_explain({:index => "a", :shard => 0, :primary => true})
    r = client.recorder.last
    r.params.should eq({"index" => "a", "shard" => "0", "primary" => "true"})
    r.body.should be_nil
  end

  it "cluster.state and cluster.stats build their path params" do
    client.cluster.state({:index => "a"})
    client.recorder.last.path.should eq "_cluster/state/_all/a"
    client.recorder.last.params.should be_empty
    client.cluster.stats({:node_id => "n1,n2"})
    client.recorder.last.path.should eq "_cluster/stats/nodes/n1,n2"
    client.recorder.last.params.should be_empty
    expect_raises(ArgumentError) { client.cluster.stats({:node_id => ".."}) }
  end

  it "nodes.stats sends node_id, metric and index_metric in the path only" do
    client.nodes.stats({:node_id => "n1", :metric => "indices,jvm", :index_metric => "docs", :level => "node"})
    r = client.recorder.last
    r.path.should eq "_nodes/n1/stats/indices,jvm/docs"
    r.params.should eq({"level" => "node"})
    client.nodes.stats({:index_metric => "docs"})
    client.recorder.last.path.should eq "_nodes/stats/indices/docs"
  end

  it "snapshot.restore sends the query params and restore_over_existing in the body" do
    client.snapshot.restore({:repository => "r", :snapshot => "s", :wait_for_completion => true,
                             :body => {"restore_over_existing" => true}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_snapshot/r/s/_restore"
    r.params.should eq({"wait_for_completion" => "true"})
    r.body.should eq %({"restore_over_existing":true})
  end

  it "snapshot.status treats repository and snapshot as optional path params" do
    client.snapshot.status
    client.recorder.last.path.should eq "_snapshot/_status"
    client.snapshot.status({:repository => "r"})
    client.recorder.last.path.should eq "_snapshot/r/_status"
    expect_raises(ArgumentError) { client.snapshot.status({:snapshot => "s"}) }
  end

  it "tasks.list and tasks.cancel use nodes and reject node_id" do
    client.tasks.list({:nodes => "n1", :parent_task_id => "n1:2"})
    client.recorder.last.path.should eq "_tasks"
    client.recorder.last.params.should eq({"nodes" => "n1", "parent_task_id" => "n1:2"})
    expect_raises(ArgumentError) { client.tasks.list({:node_id => "n1"}) }
    expect_raises(ArgumentError) { client.tasks.cancel({:node_id => "n1"}) }
    client.recorder.requests.size.should eq 1
  end
end
