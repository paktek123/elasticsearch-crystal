require "../support/fake_transport"

describe "Indices disk usage, field usage, analyzer reload and downsample (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "builds disk_usage with its params" do
    client.indices.disk_usage({:index => "i", :run_expensive_tasks => true, :flush => false})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "i/_disk_usage"
    r.params.should eq({"run_expensive_tasks" => "true", "flush" => "false"})
  end

  it "builds field_usage_stats and joins Array values" do
    arguments = {:index => ["a", "b"], :fields => ["x", "y"], :expand_wildcards => ["open", "hidden"]}
    client.indices.field_usage_stats(arguments)
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "a,b/_field_usage_stats"
    r.params.should eq({"fields" => "x,y", "expand_wildcards" => "open,hidden"})
    arguments.has_key?(:index).should be_true
  end

  it "builds reload_search_analyzers with its params" do
    client.indices.reload_search_analyzers({:index => "i", :resource => "synonyms.txt", :ignore_unavailable => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "i/_reload_search_analyzers"
    r.params.should eq({"resource" => "synonyms.txt", "ignore_unavailable" => "true"})
  end

  it "builds downsample with a body and encodes the names" do
    client.indices.downsample({:index => "src/1", :target_index => "dst", :body => {"fixed_interval" => "1h"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "src%2F1/_downsample/dst"
    r.body.should eq %({"fixed_interval":"1h"})
    r.params.should be_empty
  end

  it "raises when a required argument is missing" do
    expect_raises(ArgumentError) { client.indices.disk_usage }
    expect_raises(ArgumentError) { client.indices.field_usage_stats({:index => ""}) }
    expect_raises(ArgumentError) { client.indices.reload_search_analyzers }
    body = {"fixed_interval" => "1h"}
    expect_raises(ArgumentError) { client.indices.downsample({:target_index => "t", :body => body}) }
    expect_raises(ArgumentError) { client.indices.downsample({:index => "i", :body => body}) }
    expect_raises(ArgumentError) { client.indices.downsample({:index => "i", :target_index => "t"}) }
    expect_raises(ArgumentError) { client.indices.downsample({:index => "*", :target_index => "t", :body => body}) }
    client.recorder.requests.should be_empty
  end

  it "rejects unknown params" do
    expect_raises(ArgumentError) { client.indices.disk_usage({:index => "i", :resource => "r"}) }
    client.recorder.requests.should be_empty
  end
end
