require "../support/fake_transport"

describe "ML anomaly detection job request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "puts a job" do
    client.ml.put_job({:job_id => "j1", :body => {"description" => "d"}, :allow_no_indices => true,
                       :expand_wildcards => "open", :ignore_throttled => false, :ignore_unavailable => true})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/anomaly_detectors/j1"
    r.body.should eq %({"description":"d"})
    r.params.should eq({"allow_no_indices" => "true", "expand_wildcards" => "open",
                        "ignore_throttled" => "false", "ignore_unavailable" => "true"})
  end

  it "gets all jobs or a list of them" do
    client.ml.get_jobs
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/anomaly_detectors"
    r.params.should be_empty
    r.body.should be_nil

    client.ml.get_jobs({:job_id => ["j1", "j2"], :allow_no_match => true, :exclude_generated => true})
    r = client.recorder.last
    r.path.should eq "_ml/anomaly_detectors/j1,j2"
    r.params.should eq({"allow_no_match" => "true", "exclude_generated" => "true"})
  end

  it "gets job stats with and without a job ID" do
    client.ml.get_job_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/anomaly_detectors/_stats"

    client.ml.get_job_stats({:job_id => "j1", :allow_no_match => false})
    r = client.recorder.last
    r.path.should eq "_ml/anomaly_detectors/j1/_stats"
    r.params.should eq({"allow_no_match" => "false"})
  end

  it "updates a job" do
    client.ml.update_job({:job_id => "j1", :body => {"description" => "d"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/anomaly_detectors/j1/_update"
    r.params.should be_empty
    r.body.should eq %({"description":"d"})
  end

  it "deletes a job" do
    client.ml.delete_job({:job_id => "j1", :force => true, :delete_user_annotations => true, :wait_for_completion => false})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/anomaly_detectors/j1"
    r.params.should eq({"force" => "true", "delete_user_annotations" => "true", "wait_for_completion" => "false"})
  end

  it "gets ML info" do
    client.ml.info
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/info"
    r.params.should be_empty
    r.body.should be_nil
  end

  it "percent-encodes job ids and keeps the caller's arguments" do
    arguments = {:job_id => "a/b?c#"}
    client.ml.delete_job(arguments)
    client.recorder.last.path.should eq "_ml/anomaly_detectors/a%2Fb%3Fc%23"
    arguments.should eq({:job_id => "a/b?c#"})
  end

  it "rejects missing, blank and dot-segment ids, and a missing body" do
    expect_raises(ArgumentError) { client.ml.put_job({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.put_job({:job_id => "j1"}) }
    expect_raises(ArgumentError) { client.ml.update_job({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.update_job({:job_id => "j1"}) }
    expect_raises(ArgumentError) { client.ml.delete_job }
    expect_raises(ArgumentError) { client.ml.delete_job({:job_id => ".."}) }
    expect_raises(ArgumentError) { client.ml.get_jobs({:job_id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_job_stats({:job_id => "."}) }
    client.recorder.requests.should be_empty
  end
end
