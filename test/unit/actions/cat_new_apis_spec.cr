require "../support/fake_transport"

describe "Cat component template, transform and ML requests (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "component_templates builds the request with and without :name" do
    client.cat.component_templates
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/component_templates"

    client.cat.component_templates({:name => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :local => "1", :master_timeout => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/component_templates/a,b"
    r.params.keys.sort.should eq ["bytes", "format", "h", "local", "master_timeout", "s", "time"]
    expect_raises(ArgumentError) { client.cat.component_templates({:nope => true}) }
  end

  it "transforms builds the request with and without :transform_id" do
    client.cat.transforms
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/transforms"

    client.cat.transforms({:transform_id => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :allow_no_match => "1", :from => "1", :size => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/transforms/a,b"
    r.params.keys.sort.should eq ["allow_no_match", "bytes", "format", "from", "h", "s", "size", "time"]
    expect_raises(ArgumentError) { client.cat.transforms({:nope => true}) }
  end

  it "ml_jobs builds the request with and without :job_id" do
    client.cat.ml_jobs
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/ml/anomaly_detectors"

    client.cat.ml_jobs({:job_id => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :allow_no_match => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/ml/anomaly_detectors/a,b"
    r.params.keys.sort.should eq ["allow_no_match", "bytes", "format", "h", "s", "time"]
    expect_raises(ArgumentError) { client.cat.ml_jobs({:nope => true}) }
  end

  it "ml_datafeeds builds the request with and without :datafeed_id" do
    client.cat.ml_datafeeds
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/ml/datafeeds"

    client.cat.ml_datafeeds({:datafeed_id => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :allow_no_match => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/ml/datafeeds/a,b"
    r.params.keys.sort.should eq ["allow_no_match", "bytes", "format", "h", "s", "time"]
    expect_raises(ArgumentError) { client.cat.ml_datafeeds({:nope => true}) }
  end

  it "ml_data_frame_analytics builds the request with and without :id" do
    client.cat.ml_data_frame_analytics
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/ml/data_frame/analytics"

    client.cat.ml_data_frame_analytics({:id => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :allow_no_match => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/ml/data_frame/analytics/a,b"
    r.params.keys.sort.should eq ["allow_no_match", "bytes", "format", "h", "s", "time"]
    expect_raises(ArgumentError) { client.cat.ml_data_frame_analytics({:nope => true}) }
  end

  it "ml_trained_models builds the request with and without :model_id" do
    client.cat.ml_trained_models
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/ml/trained_models"

    client.cat.ml_trained_models({:model_id => ["a", "b"], :format => "json", :h => "id", :s => "id", :bytes => "b", :time => "ms", :allow_no_match => "1", :from => "1", :size => "1"})
    r = client.recorder.last
    r.path.should eq "_cat/ml/trained_models/a,b"
    r.params.keys.sort.should eq ["allow_no_match", "bytes", "format", "from", "h", "s", "size", "time"]
    expect_raises(ArgumentError) { client.cat.ml_trained_models({:nope => true}) }
  end
end
