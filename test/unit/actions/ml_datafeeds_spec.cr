require "../support/fake_transport"

describe "ML datafeed request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  index_params = {"allow_no_indices" => "true", "expand_wildcards" => "open",
                  "ignore_throttled" => "false", "ignore_unavailable" => "true"}

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "puts and updates a datafeed" do
    body = {"job_id" => "j1"}
    client.ml.put_datafeed({:datafeed_id => "d1", :body => body, :allow_no_indices => true,
                            :expand_wildcards => "open", :ignore_throttled => false, :ignore_unavailable => true})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/datafeeds/d1"
    r.params.should eq index_params
    r.body.should eq %({"job_id":"j1"})

    client.ml.update_datafeed({:datafeed_id => "d1", :body => body, :allow_no_indices => true,
                               :expand_wildcards => "open", :ignore_throttled => false, :ignore_unavailable => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/datafeeds/d1/_update"
    r.params.should eq index_params
    r.body.should eq %({"job_id":"j1"})
  end

  it "gets all datafeeds or a list of them" do
    client.ml.get_datafeeds
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/datafeeds"
    r.params.should be_empty
    r.body.should be_nil

    client.ml.get_datafeeds({:datafeed_id => ["d1", "d2"], :allow_no_match => true, :exclude_generated => true})
    r = client.recorder.last
    r.path.should eq "_ml/datafeeds/d1,d2"
    r.params.should eq({"allow_no_match" => "true", "exclude_generated" => "true"})
  end

  it "gets datafeed stats with and without a datafeed ID" do
    client.ml.get_datafeed_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/datafeeds/_stats"

    client.ml.get_datafeed_stats({:datafeed_id => "d1", :allow_no_match => false})
    r = client.recorder.last
    r.path.should eq "_ml/datafeeds/d1/_stats"
    r.params.should eq({"allow_no_match" => "false"})
  end

  it "deletes a datafeed" do
    client.ml.delete_datafeed({:datafeed_id => "d1", :force => true})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/datafeeds/d1"
    r.params.should eq({"force" => "true"})
    r.body.should be_nil
  end

  it "starts and stops a datafeed" do
    client.ml.start_datafeed({:datafeed_id => "d1", :start => "1", :end => "2", :timeout => "1m"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/datafeeds/d1/_start"
    r.params.should eq({"start" => "1", "end" => "2", "timeout" => "1m"})
    r.body.should be_nil

    client.ml.stop_datafeed({:datafeed_id => ["d1", "d2"], :allow_no_match => true, :close_job => true,
                             :force => false, :timeout => "1m"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/datafeeds/d1,d2/_stop"
    r.params.should eq({"allow_no_match" => "true", "close_job" => "true", "force" => "false", "timeout" => "1m"})
    r.body.should be_nil

    client.ml.start_datafeed({:datafeed_id => "d1", :body => {"start" => "1"}})
    client.recorder.last.body.should eq %({"start":"1"})
    client.ml.stop_datafeed({:datafeed_id => "_all", :body => {"force" => true}})
    client.recorder.last.path.should eq "_ml/datafeeds/_all/_stop"
    client.recorder.last.body.should eq %({"force":true})
  end

  it "previews an existing datafeed with GET" do
    client.ml.preview_datafeed({:datafeed_id => "d1", :start => "1", :end => "2"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/datafeeds/d1/_preview"
    r.params.should eq({"start" => "1", "end" => "2"})
    r.body.should be_nil
  end

  it "previews a configuration with POST" do
    client.ml.preview_datafeed({:body => {"datafeed_config" => "c"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/datafeeds/_preview"
    r.body.should eq %({"datafeed_config":"c"})
  end

  it "percent-encodes datafeed ids and keeps the caller's arguments" do
    arguments = {:datafeed_id => "a/b?c#"}
    client.ml.delete_datafeed(arguments)
    client.recorder.last.path.should eq "_ml/datafeeds/a%2Fb%3Fc%23"
    arguments.should eq({:datafeed_id => "a/b?c#"})
  end

  it "rejects missing, blank, nil and dot-segment ids, and a missing body" do
    expect_raises(ArgumentError) { client.ml.put_datafeed({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.put_datafeed({:datafeed_id => "d1"}) }
    expect_raises(ArgumentError) { client.ml.update_datafeed({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.update_datafeed({:datafeed_id => "d1"}) }
    expect_raises(ArgumentError) { client.ml.delete_datafeed }
    expect_raises(ArgumentError) { client.ml.delete_datafeed({:datafeed_id => ".."}) }
    expect_raises(ArgumentError) { client.ml.start_datafeed }
    expect_raises(ArgumentError) { client.ml.stop_datafeed }
    expect_raises(ArgumentError) { client.ml.stop_datafeed({:datafeed_id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_datafeeds({:datafeed_id => nil}) }
    expect_raises(ArgumentError) { client.ml.get_datafeeds({:datafeed_id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_datafeed_stats({:datafeed_id => nil}) }
    expect_raises(ArgumentError) { client.ml.preview_datafeed }
    expect_raises(ArgumentError) { client.ml.preview_datafeed({:datafeed_id => nil, :body => {"a" => "b"}}) }
    client.recorder.requests.should be_empty
  end
end
