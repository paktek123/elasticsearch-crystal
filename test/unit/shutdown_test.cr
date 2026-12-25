require "./support/fake_transport"

describe "Shutdown APIs (request shape)" do
  it "put_node sends the body of a PUT, with timeouts in the query string" do
    client = Elasticsearch::Test::FakeClient.new
    client.shutdown.put_node({:node_id => "abc", :body => {"type" => "restart", "reason" => "upgrade"}, :master_timeout => "5s", :timeout => "10s"})
    request = client.recorder.last
    request.method.should eq "PUT"
    request.path.should eq "_nodes/abc/shutdown"
    request.params.should eq({"master_timeout" => "5s", "timeout" => "10s"})
    request.body.should eq %({"type":"restart","reason":"upgrade"})
  end

  it "get_node gets all records, or those of the given nodes" do
    client = Elasticsearch::Test::FakeClient.new
    client.shutdown.get_node
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_nodes/shutdown"
    client.shutdown.get_node({:node_id => "abc", :master_timeout => "5s"})
    client.recorder.last.path.should eq "_nodes/abc/shutdown"
    client.recorder.last.params.should eq({"master_timeout" => "5s"})
    client.shutdown.get_node({:node_id => ["a", "b/c"]})
    client.recorder.last.path.should eq "_nodes/a,b%2Fc/shutdown"
  end

  it "delete_node sends a DELETE with the encoded node ID" do
    client = Elasticsearch::Test::FakeClient.new
    client.shutdown.delete_node({:node_id => "a/b", :timeout => "10s"})
    request = client.recorder.last
    request.method.should eq "DELETE"
    request.path.should eq "_nodes/a%2Fb/shutdown"
    request.params.should eq({"timeout" => "10s"})
    request.body.should be_nil
  end

  it "rejects a missing or blank node_id or body without sending a request" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError) { client.shutdown.put_node({:node_id => "abc"}) }
    expect_raises(ArgumentError) { client.shutdown.put_node({:body => {"type" => "restart"}}) }
    expect_raises(ArgumentError) { client.shutdown.delete_node }
    expect_raises(ArgumentError) { client.shutdown.delete_node({:node_id => ""}) }
    expect_raises(ArgumentError) { client.shutdown.get_node({:node_id => ""}) }
    client.recorder.requests.empty?.should be_true
  end
end
