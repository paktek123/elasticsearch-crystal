require "../support/fake_transport"

# Rollup request construction: method, path, params and body, no cluster needed.
describe "Rollup (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_job sends PUT with the job as body" do
    client.rollup.put_job({:id => "j1", :body => {"cron" => "*/30 * * * * ?"}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_rollup/job/j1"
    r.params.empty?.should be_true
    r.body.should eq %({"cron":"*/30 * * * * ?"})
  end

  it "get_jobs and get_rollup_caps get one or all" do
    client.rollup.get_jobs
    client.rollup.get_jobs({:id => "j1"})
    client.rollup.get_rollup_caps
    client.rollup.get_rollup_caps({:id => "logs-*"})
    requests = client.recorder.requests
    requests.map(&.method).uniq.should eq ["GET"]
    requests.map(&.path).should eq ["_rollup/job/_all", "_rollup/job/j1", "_rollup/data/_all", "_rollup/data/logs-%2A"]
    requests.all? { |r| r.params.empty? && r.body.nil? }.should be_true
  end

  it "delete_job sends DELETE and start_job sends POST" do
    client.rollup.delete_job({:id => "j1"})
    client.rollup.start_job({:id => "j1"})
    requests = client.recorder.requests
    requests.map { |r| {r.method, r.path} }.should eq [{"DELETE", "_rollup/job/j1"}, {"POST", "_rollup/job/j1/_start"}]
    requests.all? { |r| r.params.empty? && r.body.nil? }.should be_true
  end

  it "stop_job sends POST with its query params" do
    client.rollup.stop_job({:id => "j1", :wait_for_completion => true, :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_rollup/job/j1/_stop"
    r.params.should eq({"wait_for_completion" => "true", "timeout" => "10s"})
    r.body.should be_nil
  end

  it "get_rollup_index_caps sends GET for one or several indices" do
    client.rollup.get_rollup_index_caps({:index => "r1"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "r1/_rollup/data"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.rollup.get_rollup_index_caps({:index => ["r1", "r2"]})
    client.recorder.last.path.should eq "r1,r2/_rollup/data"
  end

  it "rollup_search sends POST with body and query params" do
    client.rollup.rollup_search({:index => "r1", :body => {"size" => 0}, :typed_keys => true, :rest_total_hits_as_int => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "r1/_rollup_search"
    r.params.should eq({"typed_keys" => "true", "rest_total_hits_as_int" => "true"})
    r.body.should eq %({"size":0})
  end

  it "escapes path params" do
    client.rollup.delete_job({:id => "a/b?c"})
    client.recorder.last.path.should eq "_rollup/job/a%2Fb%3Fc"
    client.rollup.get_rollup_index_caps({:index => "a/b"})
    client.recorder.last.path.should eq "a%2Fb/_rollup/data"
  end

  it "requires :id, :index and :body, and rejects blank or dot values" do
    expect_raises(ArgumentError, "id") { client.rollup.put_job({:body => "{}"}) }
    expect_raises(ArgumentError, "body") { client.rollup.put_job({:id => "j1"}) }
    expect_raises(ArgumentError, "id") { client.rollup.delete_job }
    expect_raises(ArgumentError, "id") { client.rollup.start_job }
    expect_raises(ArgumentError, "id") { client.rollup.stop_job }
    expect_raises(ArgumentError, "index") { client.rollup.get_rollup_index_caps }
    expect_raises(ArgumentError, "index") { client.rollup.rollup_search({:body => "{}"}) }
    expect_raises(ArgumentError, "body") { client.rollup.rollup_search({:index => "r1"}) }
    ["", ".."].each do |value|
      expect_raises(ArgumentError) { client.rollup.get_jobs({:id => value}) }
      expect_raises(ArgumentError) { client.rollup.delete_job({:id => value}) }
      expect_raises(ArgumentError) { client.rollup.get_rollup_index_caps({:index => value}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.rollup.get_jobs({:bogus => "1"}) }
    expect_raises(ArgumentError) { client.rollup.stop_job({:id => "j1", :bogus => "1"}) }
  end
end
