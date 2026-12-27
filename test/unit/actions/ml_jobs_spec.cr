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

  it "opens, closes, resets and flushes a job" do
    cases = [
      {-> { client.ml.open_job({:job_id => "j1", :timeout => "1m"}) }, "_open", {"timeout" => "1m"}},
      {-> { client.ml.close_job({:job_id => "j1", :allow_no_match => true, :force => true, :timeout => "1m"}) },
       "_close", {"allow_no_match" => "true", "force" => "true", "timeout" => "1m"}},
      {-> { client.ml.reset_job({:job_id => "j1", :wait_for_completion => false, :delete_user_annotations => true}) },
       "_reset", {"wait_for_completion" => "false", "delete_user_annotations" => "true"}},
      {-> { client.ml.flush_job({:job_id => "j1", :advance_time => "1", :calc_interim => true, :end => "3", :skip_time => "4", :start => "2"}) },
       "_flush", {"advance_time" => "1", "calc_interim" => "true", "end" => "3", "skip_time" => "4", "start" => "2"}},
      {-> { client.ml.forecast({:job_id => "j1", :duration => "1d", :expires_in => "2d", :max_model_memory => "20mb"}) },
       "_forecast", {"duration" => "1d", "expires_in" => "2d", "max_model_memory" => "20mb"}},
    ]

    cases.each do |(call, action, params)|
      call.call
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_ml/anomaly_detectors/j1/#{action}"
      r.params.should eq params
      r.body.should be_nil
    end
  end

  it "accepts an optional body on open, close, flush and forecast" do
    body = {"timeout" => "1m"}
    client.ml.open_job({:job_id => "j1", :body => body})
    client.ml.close_job({:job_id => "j1", :body => body})
    client.ml.flush_job({:job_id => "j1", :body => body})
    client.ml.forecast({:job_id => "j1", :body => body})
    client.recorder.requests.map(&.body).should eq Array.new(4, %({"timeout":"1m"}))
    client.recorder.requests.map(&.params.empty?).should eq Array.new(4, true)
  end

  it "posts data as NDJSON" do
    client.ml.post_data({:job_id => "j1", :body => [{"data" => 1}, {"data" => 2}], :reset_start => "1", :reset_end => "2"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/anomaly_detectors/j1/_data"
    r.params.should eq({"reset_start" => "1", "reset_end" => "2"})
    r.body.should eq %({"data":1}\n{"data":2}\n)

    client.ml.post_data({:job_id => "j1", :body => %({"data":3})})
    client.recorder.last.body.should eq %({"data":3}\n)
  end

  it "deletes all forecasts or the listed ones" do
    client.ml.delete_forecast({:job_id => "j1"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/anomaly_detectors/j1/_forecast"
    r.params.should be_empty
    r.body.should be_nil

    client.ml.delete_forecast({:job_id => "j1", :forecast_id => ["f1", "f/2"], :allow_no_forecasts => true, :timeout => "1m"})
    r = client.recorder.last
    r.path.should eq "_ml/anomaly_detectors/j1/_forecast/f1,f%2F2"
    r.params.should eq({"allow_no_forecasts" => "true", "timeout" => "1m"})
  end

  it "estimates model memory" do
    client.ml.estimate_model_memory({:body => {"analysis_config" => "c"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/anomaly_detectors/_estimate_model_memory"
    r.params.should be_empty
    r.body.should eq %({"analysis_config":"c"})
  end

  it "percent-encodes job ids on job operations" do
    client.ml.open_job({:job_id => "a/b"})
    client.recorder.last.path.should eq "_ml/anomaly_detectors/a%2Fb/_open"
  end

  it "rejects job operations with a missing job ID or body" do
    expect_raises(ArgumentError) { client.ml.open_job }
    expect_raises(ArgumentError) { client.ml.close_job }
    expect_raises(ArgumentError) { client.ml.reset_job }
    expect_raises(ArgumentError) { client.ml.flush_job }
    expect_raises(ArgumentError) { client.ml.post_data({:body => [{"a" => 1}]}) }
    expect_raises(ArgumentError) { client.ml.post_data({:job_id => "j1"}) }
    expect_raises(ArgumentError) { client.ml.post_data({:job_id => "j1", :body => {"a" => 1}}) }
    expect_raises(ArgumentError) { client.ml.forecast }
    expect_raises(ArgumentError) { client.ml.delete_forecast }
    expect_raises(ArgumentError) { client.ml.delete_forecast({:job_id => "j1", :forecast_id => ""}) }
    expect_raises(ArgumentError) { client.ml.delete_forecast({:job_id => "j1", :forecast_id => nil}) }
    expect_raises(ArgumentError) { client.ml.estimate_model_memory }
    client.recorder.requests.should be_empty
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
