require "../support/fake_transport"

describe "ML data frame analytics request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "puts a job" do
    client.ml.put_data_frame_analytics({:id => "d1", :body => {"description" => "d"}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ml/data_frame/analytics/d1"
    r.params.should be_empty
    r.body.should eq %({"description":"d"})
  end

  it "gets all jobs or a list of them" do
    client.ml.get_data_frame_analytics
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/data_frame/analytics"
    r.params.should be_empty
    r.body.should be_nil

    client.ml.get_data_frame_analytics({:id => ["d1", "d2"], :allow_no_match => true, :from => 1, :size => 2,
                                        :exclude_generated => true})
    r = client.recorder.last
    r.path.should eq "_ml/data_frame/analytics/d1,d2"
    r.params.should eq({"allow_no_match" => "true", "from" => "1", "size" => "2", "exclude_generated" => "true"})
  end

  it "gets job stats with and without an ID" do
    client.ml.get_data_frame_analytics_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_ml/data_frame/analytics/_stats"

    client.ml.get_data_frame_analytics_stats({:id => "d1", :allow_no_match => false, :from => 1, :size => 2, :verbose => true})
    r = client.recorder.last
    r.path.should eq "_ml/data_frame/analytics/d1/_stats"
    r.params.should eq({"allow_no_match" => "false", "from" => "1", "size" => "2", "verbose" => "true"})
  end

  it "updates a job" do
    client.ml.update_data_frame_analytics({:id => "d1", :body => {"description" => "d"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ml/data_frame/analytics/d1/_update"
    r.params.should be_empty
    r.body.should eq %({"description":"d"})
  end

  it "deletes a job" do
    client.ml.delete_data_frame_analytics({:id => "d1", :force => true, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ml/data_frame/analytics/d1"
    r.params.should eq({"force" => "true", "timeout" => "5s"})
  end

  it "percent-encodes job ids and keeps the caller's arguments" do
    arguments = {:id => "a/b?c#"}
    client.ml.delete_data_frame_analytics(arguments)
    client.recorder.last.path.should eq "_ml/data_frame/analytics/a%2Fb%3Fc%23"
    arguments.should eq({:id => "a/b?c#"})
  end

  it "rejects missing, blank and dot-segment ids, and a missing body" do
    expect_raises(ArgumentError) { client.ml.put_data_frame_analytics({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.put_data_frame_analytics({:id => "d1"}) }
    expect_raises(ArgumentError) { client.ml.update_data_frame_analytics({:body => {"a" => "b"}}) }
    expect_raises(ArgumentError) { client.ml.update_data_frame_analytics({:id => "d1"}) }
    expect_raises(ArgumentError) { client.ml.delete_data_frame_analytics }
    expect_raises(ArgumentError) { client.ml.delete_data_frame_analytics({:id => ".."}) }
    expect_raises(ArgumentError) { client.ml.get_data_frame_analytics({:id => ""}) }
    expect_raises(ArgumentError) { client.ml.get_data_frame_analytics_stats({:id => "."}) }
    client.recorder.requests.should be_empty
  end
end
