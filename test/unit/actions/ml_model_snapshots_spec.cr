require "../support/fake_transport"

describe "ML model snapshot request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  base = "_ml/anomaly_detectors/j1/model_snapshots"

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "gets all snapshots or one with GET" do
    client.ml.get_model_snapshots({:job_id => "j1", :desc => true, :start => "1", :end => "2", :from => 0, :size => 5, :sort => "timestamp"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq base
    r.params.should eq({"desc" => "true", "start" => "1", "end" => "2", "from" => "0", "size" => "5", "sort" => "timestamp"})
    r.body.should be_nil

    client.ml.get_model_snapshots({:job_id => "j1", :snapshot_id => "s1"})
    client.recorder.last.path.should eq "#{base}/s1"
  end

  it "accepts a list of snapshot IDs, encoding each one" do
    client.ml.get_model_snapshots({:job_id => "j1", :snapshot_id => ["s1", "a/b c"]})
    client.recorder.last.path.should eq "#{base}/s1,a%2Fb%20c"

    client.ml.get_model_snapshot_upgrade_stats({:job_id => "j1", :snapshot_id => ["s1", "a/b c"]})
    client.recorder.last.path.should eq "#{base}/s1,a%2Fb%20c/_upgrade/_stats"

    client.ml.get_model_snapshots({:job_id => "j1", :snapshot_id => "s1,s2"})
    client.recorder.last.path.should eq "#{base}/s1,s2"
  end

  it "rejects an empty list of snapshot IDs" do
    expect_raises(ArgumentError) { client.ml.get_model_snapshots({:job_id => "j1", :snapshot_id => [] of String}) }
    expect_raises(ArgumentError) { client.ml.get_model_snapshot_upgrade_stats({:job_id => "j1", :snapshot_id => [] of String}) }
    client.recorder.requests.should be_empty
  end

  it "gets snapshots with POST when a body is given" do
    client.ml.get_model_snapshots({:job_id => "j1", :body => {"desc" => true}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq base
    r.body.should eq %({"desc":true})
  end

  it "updates a snapshot" do
    client.ml.update_model_snapshot({:job_id => "j1", :snapshot_id => "s1", :body => {"description" => "d"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{base}/s1/_update"
    r.params.should be_empty
    r.body.should eq %({"description":"d"})
  end

  it "reverts to a snapshot, with or without a body" do
    client.ml.revert_model_snapshot({:job_id => "j1", :snapshot_id => "s1", :delete_intervening_results => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{base}/s1/_revert"
    r.params.should eq({"delete_intervening_results" => "true"})
    r.body.should be_nil

    client.ml.revert_model_snapshot({:job_id => "j1", :snapshot_id => "s1", :body => {"delete_intervening_results" => true}})
    client.recorder.last.body.should eq %({"delete_intervening_results":true})
  end

  it "deletes a snapshot" do
    client.ml.delete_model_snapshot({:job_id => "j1", :snapshot_id => "s1"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "#{base}/s1"
    r.params.should be_empty
    r.body.should be_nil
  end

  it "upgrades a snapshot and gets the upgrade stats" do
    client.ml.upgrade_job_snapshot({:job_id => "j1", :snapshot_id => "s1", :timeout => "1m", :wait_for_completion => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{base}/s1/_upgrade"
    r.params.should eq({"timeout" => "1m", "wait_for_completion" => "true"})
    r.body.should be_nil

    client.ml.get_model_snapshot_upgrade_stats({:job_id => "j1", :snapshot_id => "s1", :allow_no_match => false})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "#{base}/s1/_upgrade/_stats"
    r.params.should eq({"allow_no_match" => "false"})
    r.body.should be_nil
  end

  it "percent-encodes both ids" do
    client.ml.delete_model_snapshot({:job_id => "a/b", :snapshot_id => "c?d"})
    client.recorder.last.path.should eq "_ml/anomaly_detectors/a%2Fb/model_snapshots/c%3Fd"
  end

  it "rejects missing, nil and dot-segment ids, and a missing body" do
    expect_raises(ArgumentError) { client.ml.get_model_snapshots }
    expect_raises(ArgumentError) { client.ml.get_model_snapshots({:job_id => "j1", :snapshot_id => nil}) }
    expect_raises(ArgumentError) { client.ml.update_model_snapshot({:job_id => "j1", :body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.update_model_snapshot({:job_id => "j1", :snapshot_id => "s1"}) }
    expect_raises(ArgumentError) { client.ml.revert_model_snapshot({:job_id => "j1"}) }
    expect_raises(ArgumentError) { client.ml.revert_model_snapshot({:snapshot_id => "s1"}) }
    expect_raises(ArgumentError) { client.ml.delete_model_snapshot({:job_id => "j1"}) }
    expect_raises(ArgumentError) { client.ml.delete_model_snapshot({:job_id => "j1", :snapshot_id => ".."}) }
    expect_raises(ArgumentError) { client.ml.upgrade_job_snapshot({:job_id => "j1", :snapshot_id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_model_snapshot_upgrade_stats({:job_id => "j1"}) }
    client.recorder.requests.should be_empty
  end
end
