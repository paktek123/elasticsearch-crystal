require "./support/fake_transport"

describe "Enrich APIs (request shape)" do
  it "put_policy sends the policy as the body of a PUT" do
    client = Elasticsearch::Test::FakeClient.new
    client.enrich.put_policy({:name => "p1", :body => {"match" => {"indices" => "users"}}, :master_timeout => "5s"})
    request = client.recorder.last
    request.method.should eq "PUT"
    request.path.should eq "_enrich/policy/p1"
    request.params.should eq({"master_timeout" => "5s"})
    request.body.should eq %({"match":{"indices":"users"}})
  end

  it "get_policy lists all policies, or the named ones" do
    client = Elasticsearch::Test::FakeClient.new
    client.enrich.get_policy
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_enrich/policy"
    client.enrich.get_policy({:name => "p1"})
    client.recorder.last.path.should eq "_enrich/policy/p1"
    client.enrich.get_policy({:name => ["p1", "p2"]})
    client.recorder.last.path.should eq "_enrich/policy/p1,p2"
    client.recorder.last.params.empty?.should be_true
  end

  it "delete_policy sends a DELETE with the encoded name" do
    client = Elasticsearch::Test::FakeClient.new
    client.enrich.delete_policy({:name => "a/b"})
    client.recorder.last.method.should eq "DELETE"
    client.recorder.last.path.should eq "_enrich/policy/a%2Fb"
  end

  it "execute_policy sends wait_for_completion in the query string" do
    client = Elasticsearch::Test::FakeClient.new
    client.enrich.execute_policy({:name => "p1", :wait_for_completion => false})
    request = client.recorder.last
    request.method.should eq "PUT"
    request.path.should eq "_enrich/policy/p1/_execute"
    request.params.should eq({"wait_for_completion" => "false"})
    request.body.should be_nil
    request.retry.should be_false
  end

  it "stats sends a GET" do
    client = Elasticsearch::Test::FakeClient.new
    client.enrich.stats
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_enrich/_stats"
  end

  it "rejects a missing or blank name or body without sending a request" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError) { client.enrich.put_policy({:name => "p1"}) }
    expect_raises(ArgumentError) { client.enrich.delete_policy }
    expect_raises(ArgumentError) { client.enrich.execute_policy({:name => ""}) }
    expect_raises(ArgumentError) { client.enrich.get_policy({:name => ""}) }
    client.recorder.requests.empty?.should be_true
  end
end
