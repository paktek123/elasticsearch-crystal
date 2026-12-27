require "../support/fake_transport"

# CCR request construction: method, path, query params and body, no cluster needed.
describe "CCR (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "follow sends PUT with the body and query params" do
    client.ccr.follow({:index => "f1", :body => {"remote_cluster" => "r", "leader_index" => "l1"},
                       :master_timeout => "5s", :wait_for_active_shards => "1"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "f1/_ccr/follow"
    r.params.should eq({"master_timeout" => "5s", "wait_for_active_shards" => "1"})
    r.body.should eq %({"remote_cluster":"r","leader_index":"l1"})
  end

  it "pause_follow sends POST without a body" do
    client.ccr.pause_follow({:index => "f1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "f1/_ccr/pause_follow"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "resume_follow sends POST with an optional body" do
    client.ccr.resume_follow({:index => "f1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "f1/_ccr/resume_follow"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil

    client.ccr.resume_follow({:index => "f1", :body => {"max_read_request_operation_count" => 10}})
    r = client.recorder.last
    r.params.empty?.should be_true
    r.body.should eq %({"max_read_request_operation_count":10})
  end

  it "unfollow sends POST without a body" do
    client.ccr.unfollow({:index => "f1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "f1/_ccr/unfollow"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "follow_info sends GET" do
    client.ccr.follow_info({:index => "f1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "f1/_ccr/info"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "follow_stats sends GET" do
    client.ccr.follow_stats({:index => "f1", :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "f1/_ccr/stats"
    r.params.should eq({"timeout" => "5s"})
    r.body.should be_nil
  end

  it "forget_follower sends POST with the body" do
    client.ccr.forget_follower({:index => "l1", :body => {"follower_index" => "f1"}, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "l1/_ccr/forget_follower"
    r.params.should eq({"timeout" => "5s"})
    r.body.should eq %({"follower_index":"f1"})
  end

  it "follow_info and follow_stats accept a list of indices" do
    client.ccr.follow_info({:index => ["a", "b"]})
    client.recorder.last.path.should eq "a,b/_ccr/info"
    client.ccr.follow_stats({:index => ["a", "b"]})
    client.recorder.last.path.should eq "a,b/_ccr/stats"
  end

  it "percent-encodes index names in the path" do
    client.ccr.unfollow({:index => "a/b?c"})
    client.recorder.last.path.should eq "a%2Fb%3Fc/_ccr/unfollow"
    client.ccr.follow_info({:index => ["logs-*"]})
    client.recorder.last.path.should eq "logs-%2A/_ccr/info"
    expect_raises(ArgumentError) { client.ccr.follow_info({:index => "a/b"}) }
    expect_raises(ArgumentError) { client.ccr.unfollow({:index => ".."}) }
  end

  it "rejects a list of indices where a single name is needed" do
    expect_raises(ArgumentError) { client.ccr.follow({:index => ["a", "b"], :body => {"leader_index" => "l"}}) }
    expect_raises(ArgumentError) { client.ccr.pause_follow({:index => ["a", "b"]}) }
    expect_raises(ArgumentError) { client.ccr.resume_follow({:index => ["a", "b"]}) }
    expect_raises(ArgumentError) { client.ccr.unfollow({:index => ["a", "b"]}) }
    expect_raises(ArgumentError) { client.ccr.forget_follower({:index => ["a", "b"], :body => {"follower_index" => "f"}}) }
    client.recorder.requests.empty?.should be_true
  end

  it "raises without the required :index" do
    expect_raises(ArgumentError) { client.ccr.follow({:body => {"leader_index" => "l"}}) }
    expect_raises(ArgumentError) { client.ccr.pause_follow }
    expect_raises(ArgumentError) { client.ccr.resume_follow }
    expect_raises(ArgumentError) { client.ccr.unfollow }
    expect_raises(ArgumentError) { client.ccr.follow_info }
    expect_raises(ArgumentError) { client.ccr.follow_stats }
    expect_raises(ArgumentError) { client.ccr.forget_follower({:body => {"follower_index" => "f"}}) }
    client.recorder.requests.empty?.should be_true
  end

  it "raises without the required :body" do
    expect_raises(ArgumentError) { client.ccr.follow({:index => "f1"}) }
    expect_raises(ArgumentError) { client.ccr.forget_follower({:index => "l1"}) }
    client.recorder.requests.empty?.should be_true
  end

  it "raises on a blank, nil or empty :index without sending a request" do
    ["", nil, [] of String].each do |index|
      expect_raises(ArgumentError) { client.ccr.follow({:index => index, :body => {"leader_index" => "l"}}) }
      expect_raises(ArgumentError) { client.ccr.forget_follower({:index => index, :body => {"follower_index" => "f"}}) }
      expect_raises(ArgumentError) { client.ccr.pause_follow({:index => index}) }
      expect_raises(ArgumentError) { client.ccr.resume_follow({:index => index}) }
      expect_raises(ArgumentError) { client.ccr.unfollow({:index => index}) }
      expect_raises(ArgumentError) { client.ccr.follow_info({:index => index}) }
      expect_raises(ArgumentError) { client.ccr.follow_stats({:index => index}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "raises on a nil :body" do
    expect_raises(ArgumentError) { client.ccr.follow({:index => "f1", :body => nil}) }
    expect_raises(ArgumentError) { client.ccr.forget_follower({:index => "l1", :body => nil}) }
    client.recorder.requests.empty?.should be_true
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.ccr.pause_follow({:index => "a", :timeout => "1s"}) }
    expect_raises(ArgumentError) { client.ccr.follow_stats({:index => "a", :master_timeout => "1s"}) }
  end

  it "put_auto_follow_pattern sends PUT with the body and query params" do
    client.ccr.put_auto_follow_pattern({:name => "p1", :body => {"remote_cluster" => "r"}, :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ccr/auto_follow/p1"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should eq %({"remote_cluster":"r"})
  end

  it "get_auto_follow_pattern sends GET for all or one pattern" do
    client.ccr.get_auto_follow_pattern
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ccr/auto_follow"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.ccr.get_auto_follow_pattern({:name => "p1", :master_timeout => "5s"})
    r = client.recorder.last
    r.path.should eq "_ccr/auto_follow/p1"
    r.params.should eq({"master_timeout" => "5s"})
  end

  it "delete, pause and resume auto-follow patterns send the right requests" do
    client.ccr.delete_auto_follow_pattern({:name => "p1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ccr/auto_follow/p1"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil

    client.ccr.pause_auto_follow_pattern({:name => "p1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ccr/auto_follow/p1/pause"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil

    client.ccr.resume_auto_follow_pattern({:name => "p1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ccr/auto_follow/p1/resume"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "stats sends GET with the query params" do
    client.ccr.stats({:master_timeout => "5s", :timeout => "1s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ccr/stats"
    r.params.should eq({"master_timeout" => "5s", "timeout" => "1s"})
    r.body.should be_nil
  end

  it "percent-encodes the auto-follow pattern name" do
    client.ccr.delete_auto_follow_pattern({:name => "a/b?c"})
    client.recorder.last.path.should eq "_ccr/auto_follow/a%2Fb%3Fc"
  end

  it "raises on missing or blank auto-follow arguments without sending a request" do
    body = {"remote_cluster" => "r"}
    expect_raises(ArgumentError) { client.ccr.put_auto_follow_pattern({:body => body}) }
    expect_raises(ArgumentError) { client.ccr.put_auto_follow_pattern({:name => "p1"}) }
    expect_raises(ArgumentError) { client.ccr.delete_auto_follow_pattern }
    expect_raises(ArgumentError) { client.ccr.pause_auto_follow_pattern }
    expect_raises(ArgumentError) { client.ccr.resume_auto_follow_pattern }
    ["", "..", nil].each do |name|
      expect_raises(ArgumentError) { client.ccr.put_auto_follow_pattern({:name => name, :body => body}) }
      expect_raises(ArgumentError) { client.ccr.get_auto_follow_pattern({:name => name}) }
      expect_raises(ArgumentError) { client.ccr.delete_auto_follow_pattern({:name => name}) }
      expect_raises(ArgumentError) { client.ccr.pause_auto_follow_pattern({:name => name}) }
      expect_raises(ArgumentError) { client.ccr.resume_auto_follow_pattern({:name => name}) }
    end
    client.recorder.requests.empty?.should be_true
  end
end
