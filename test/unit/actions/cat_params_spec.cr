require "../support/fake_transport"

describe "Cat request params (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "recovery sends active_only, detailed and the index path" do
    client.cat.recovery({:index => "logs", :active_only => true, :detailed => true})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_cat/recovery/logs"
    r.params["active_only"].should eq "true"
    r.params["detailed"].should eq "true"
  end

  it "recovery rejects params that are not in the spec" do
    expect_raises(ArgumentError) { client.cat.recovery({:local => true}) }
  end

  it "segments puts index in the path and sends the index options" do
    client.cat.segments({:index => "logs", :expand_wildcards => "open", :ignore_unavailable => true,
                         :allow_no_indices => true, :allow_closed => true, :master_timeout => "5s"})
    r = client.recorder.last
    r.path.should eq "_cat/segments/logs"
    r.params["expand_wildcards"].should eq "open"
    r.params["ignore_unavailable"].should eq "true"
    r.params["allow_no_indices"].should eq "true"
    r.params["allow_closed"].should eq "true"
    r.params["master_timeout"].should eq "5s"
    r.params.has_key?("index").should be_false
  end

  it "tasks sends the 9.x params" do
    client.cat.tasks({:nodes => "node-1", :parent_task_id => "node-1:7", :timeout => "10s", :wait_for_completion => true})
    r = client.recorder.last
    r.path.should eq "_cat/tasks"
    r.params["nodes"].should eq "node-1"
    r.params["parent_task_id"].should eq "node-1:7"
    r.params["timeout"].should eq "10s"
    r.params["wait_for_completion"].should eq "true"
    expect_raises(ArgumentError) { client.cat.tasks({:parent_task => "-1"}) }
  end

  it "templates and thread_pool put their filters in the path" do
    client.cat.templates({:name => "logs-*"})
    client.recorder.last.path.should eq "_cat/templates/logs-%2A"
    client.recorder.last.params.has_key?("name").should be_false

    client.cat.thread_pool({:thread_pool_patterns => "write,search"})
    client.recorder.last.path.should eq "_cat/thread_pool/write,search"
  end
end
