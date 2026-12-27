require "../support/fake_transport"

describe "ML anomaly result request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  cases = [
    {"buckets", ->(c : Elasticsearch::Test::FakeClient, a : Hash(Symbol, String | Hash(String, String))) { c.ml.get_buckets(a) },
     [:anomaly_score, :desc, :end, :exclude_interim, :expand, :from, :size, :sort, :start]},
    {"records", ->(c : Elasticsearch::Test::FakeClient, a : Hash(Symbol, String | Hash(String, String))) { c.ml.get_records(a) },
     [:desc, :end, :exclude_interim, :from, :record_score, :size, :sort, :start]},
    {"influencers", ->(c : Elasticsearch::Test::FakeClient, a : Hash(Symbol, String | Hash(String, String))) { c.ml.get_influencers(a) },
     [:desc, :end, :exclude_interim, :from, :influencer_score, :size, :sort, :start]},
    {"overall_buckets", ->(c : Elasticsearch::Test::FakeClient, a : Hash(Symbol, String | Hash(String, String))) { c.ml.get_overall_buckets(a) },
     [:allow_no_match, :bucket_span, :end, :exclude_interim, :overall_score, :start, :top_n]},
    {"categories", ->(c : Elasticsearch::Test::FakeClient, a : Hash(Symbol, String | Hash(String, String))) { c.ml.get_categories(a) },
     [:from, :partition_field_value, :size]},
  ]

  cases.each do |(suffix, call, query)|
    it "gets #{suffix} with GET and query params, or POST with a body" do
      arguments = {} of Symbol => String | Hash(String, String)
      arguments[:job_id] = "j1"
      query.each { |key| arguments[key] = "1" }
      call.call(client, arguments)
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_ml/anomaly_detectors/j1/results/#{suffix}"
      r.params.should eq query.to_h { |key| {key.to_s, "1"} }
      r.body.should be_nil

      call.call(client, {:job_id => "j1", :body => {"start" => "1"}})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_ml/anomaly_detectors/j1/results/#{suffix}"
      r.params.should be_empty
      r.body.should eq %({"start":"1"})
    end

    it "requires a job ID and encodes it for #{suffix}" do
      expect_raises(ArgumentError) { call.call(client, {} of Symbol => String | Hash(String, String)) }
      expect_raises(ArgumentError) { call.call(client, {:job_id => ""} of Symbol => String | Hash(String, String)) }
      expect_raises(ArgumentError) { call.call(client, {:job_id => ".."} of Symbol => String | Hash(String, String)) }
      client.recorder.requests.should be_empty

      call.call(client, {:job_id => "a/b"} of Symbol => String | Hash(String, String))
      client.recorder.last.path.should eq "_ml/anomaly_detectors/a%2Fb/results/#{suffix}"
    end
  end

  it "gets a single bucket or category" do
    client.ml.get_buckets({:job_id => "j1", :timestamp => 1_700_000_000_000_i64})
    client.recorder.last.path.should eq "_ml/anomaly_detectors/j1/results/buckets/1700000000000"
    client.ml.get_buckets({:job_id => "j1", :timestamp => "a/b", :body => {"expand" => true}})
    client.recorder.last.method.should eq "POST"
    client.recorder.last.path.should eq "_ml/anomaly_detectors/j1/results/buckets/a%2Fb"
    client.ml.get_categories({:job_id => "j1", :category_id => 3})
    client.recorder.last.path.should eq "_ml/anomaly_detectors/j1/results/categories/3"
  end

  it "gets overall buckets of several jobs" do
    client.ml.get_overall_buckets({:job_id => ["j1", "j/2"]})
    client.recorder.last.path.should eq "_ml/anomaly_detectors/j1,j%2F2/results/overall_buckets"
  end

  it "rejects a nil or blank timestamp or category ID" do
    expect_raises(ArgumentError) { client.ml.get_buckets({:job_id => "j1", :timestamp => nil}) }
    expect_raises(ArgumentError) { client.ml.get_buckets({:job_id => "j1", :timestamp => ""}) }
    expect_raises(ArgumentError) { client.ml.get_categories({:job_id => "j1", :category_id => nil}) }
    expect_raises(ArgumentError) { client.ml.get_categories({:job_id => "j1", :category_id => ".."}) }
    client.recorder.requests.should be_empty
  end
end
