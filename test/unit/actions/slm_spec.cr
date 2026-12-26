require "../support/fake_transport"

# SLM request construction: method, path, query params and body, no cluster needed.
describe "SLM (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  timeouts = {"master_timeout" => "5s", "timeout" => "10s"}

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_lifecycle sends PUT with the policy as body and keeps :body out of the params" do
    client.slm.put_lifecycle({:policy_id => "p1", :body => {"schedule" => "0 30 1 * * ?"},
                              :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_slm/policy/p1"
    r.params.should eq timeouts
    r.body.should eq %({"schedule":"0 30 1 * * ?"})
  end

  it "get_lifecycle gets one policy, or all without :policy_id" do
    client.slm.get_lifecycle({:policy_id => "p1", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_slm/policy/p1"
    r.params.should eq timeouts

    client.slm.get_lifecycle
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_slm/policy"
    r.params.empty?.should be_true
  end

  it "delete_lifecycle sends DELETE" do
    client.slm.delete_lifecycle({:policy_id => "p1", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_slm/policy/p1"
    r.params.should eq timeouts
  end

  it "execute_lifecycle sends PUT to _execute" do
    client.slm.execute_lifecycle({:policy_id => "p1", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_slm/policy/p1/_execute"
    r.params.should eq timeouts
    r.retry.should be_false
  end

  it "requires :policy_id, and :body for put_lifecycle" do
    expect_raises(ArgumentError) { client.slm.put_lifecycle({:body => {"name" => "n"}, :timeout => "1s"}) }
    expect_raises(ArgumentError) { client.slm.put_lifecycle({:policy_id => "p1"}) }
    expect_raises(ArgumentError) { client.slm.delete_lifecycle }
    expect_raises(ArgumentError) { client.slm.execute_lifecycle }
    client.recorder.requests.empty?.should be_true
  end

  it "percent-encodes the policy ID and rejects '.' and '..'" do
    client.slm.execute_lifecycle({:policy_id => "a/b?c"})
    client.recorder.last.path.should eq "_slm/policy/a%2Fb%3Fc/_execute"
    expect_raises(ArgumentError) { client.slm.get_lifecycle({:policy_id => ".."}) }
    expect_raises(ArgumentError) { client.slm.delete_lifecycle({:policy_id => "."}) }
  end

  it "get_lifecycle joins an array of policy IDs" do
    client.slm.get_lifecycle({:policy_id => ["p1", "p2"]})
    client.recorder.last.path.should eq "_slm/policy/p1,p2"
  end

  it "rejects a blank :policy_id" do
    ["", " ", nil, [] of String].each do |id|
      expect_raises(ArgumentError) { client.slm.get_lifecycle({:policy_id => id}) }
      expect_raises(ArgumentError) { client.slm.put_lifecycle({:policy_id => id, :body => {"name" => "n"}}) }
      expect_raises(ArgumentError) { client.slm.delete_lifecycle({:policy_id => id}) }
      expect_raises(ArgumentError) { client.slm.execute_lifecycle({:policy_id => id}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "does not modify the caller's arguments" do
    args = {:policy_id => "p1", :body => "{}", :timeout => "1s"}
    original = args.dup
    client.slm.put_lifecycle(args)
    args.should eq original

    args.delete(:body)
    original = args.dup
    client.slm.get_lifecycle(args)
    client.slm.delete_lifecycle(args)
    client.slm.execute_lifecycle(args)
    args.should eq original
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.slm.get_lifecycle({:bogus => "1"}) }
  end

  it "execute_retention sends POST to _slm/_execute_retention" do
    client.slm.execute_retention({:master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_slm/_execute_retention"
    r.params.should eq timeouts
    r.body.should be_nil

    client.slm.execute_retention
    client.recorder.last.params.empty?.should be_true
    expect_raises(ArgumentError) { client.slm.execute_retention({:bogus => "1"}) }
  end

  it "get_stats sends GET to _slm/stats" do
    client.slm.get_stats({:master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_slm/stats"
    r.params.should eq timeouts
    r.body.should be_nil

    client.slm.get_stats
    client.recorder.last.params.empty?.should be_true
    expect_raises(ArgumentError) { client.slm.get_stats({:bogus => "1"}) }
  end

  it "get_status sends GET to _slm/status" do
    client.slm.get_status({:master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_slm/status"
    r.params.should eq timeouts
    r.body.should be_nil

    client.slm.get_status
    client.recorder.last.params.empty?.should be_true
    expect_raises(ArgumentError) { client.slm.get_status({:bogus => "1"}) }
  end

  it "start sends POST to _slm/start" do
    client.slm.start({:master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_slm/start"
    r.params.should eq timeouts
    r.body.should be_nil

    client.slm.start
    client.recorder.last.params.empty?.should be_true
    expect_raises(ArgumentError) { client.slm.start({:bogus => "1"}) }
  end

  it "stop sends POST to _slm/stop" do
    client.slm.stop({:master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_slm/stop"
    r.params.should eq timeouts
    r.body.should be_nil

    client.slm.stop
    client.recorder.last.params.empty?.should be_true
    expect_raises(ArgumentError) { client.slm.stop({:bogus => "1"}) }
  end
end
