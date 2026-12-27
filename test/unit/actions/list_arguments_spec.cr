require "../../spec_helper_base"
require "../support/fake_transport"

private def sent(request)
  {request.method, request.path, request.params.reject("index", "snapshot", "name", "fields", "node_id"), request.body}
end

describe "list arguments given as an Array" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "search takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.search(args)
    client.search({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "count takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.count(args)
    client.count({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "search_shards takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.search_shards(args)
    client.search_shards({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "delete_by_query takes an Array for :index" do
    args = {:index => ["a", "b"], :body => "{}"}
    client.delete_by_query(args)
    client.delete_by_query({:index => "a,b", :body => "{}"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "update_by_query takes an Array for :index" do
    args = {:index => ["a", "b"], :body => "{}"}
    client.update_by_query(args)
    client.update_by_query({:index => "a,b", :body => "{}"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "eql.search takes an Array for :index" do
    args = {:index => ["a", "b"], :body => "{}"}
    client.eql.search(args)
    client.eql.search({:index => "a,b", :body => "{}"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "cluster.health takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.cluster.health(args)
    client.cluster.health({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "cat.count takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.cat.count(args)
    client.cat.count({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "cat.shards takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.cat.shards(args)
    client.cat.shards({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.refresh takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.refresh(args)
    client.indices.refresh({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.recovery takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.recovery(args)
    client.indices.recovery({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.stats takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.stats(args)
    client.indices.stats({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.segments takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.segments(args)
    client.indices.segments({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.shard_stores takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.shard_stores(args)
    client.indices.shard_stores({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.exists takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.exists(args)
    client.indices.exists({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.get takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.get(args)
    client.indices.get({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.get_settings takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.get_settings(args)
    client.indices.get_settings({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.open takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.open(args)
    client.indices.open({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.close takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.close(args)
    client.indices.close({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.clear_cache takes an Array for :index" do
    args = {:index => ["a", "b"]}
    client.indices.clear_cache(args)
    client.indices.clear_cache({:index => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "msearch takes an Array for :index" do
    args = {:index => ["a", "b"], :body => [{"a" => "b"}]}
    client.msearch(args)
    client.msearch({:index => "a,b", :body => [{"a" => "b"}]})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "msearch_template takes an Array for :index" do
    args = {:index => ["a", "b"], :body => [{"a" => "b"}]}
    client.msearch_template(args)
    client.msearch_template({:index => "a,b", :body => [{"a" => "b"}]})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "search_template takes an Array for :index" do
    args = {:index => ["a", "b"], :body => "{}"}
    client.search_template(args)
    client.search_template({:index => "a,b", :body => "{}"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.exists_alias takes an Array for :index" do
    args = {:index => ["a", "b"], :name => "x"}
    client.indices.exists_alias(args)
    client.indices.exists_alias({:index => "a,b", :name => "x"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.put_alias takes an Array for :index" do
    args = {:index => ["a", "b"], :name => "x"}
    client.indices.put_alias(args)
    client.indices.put_alias({:index => "a,b", :name => "x"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "indices.put_mapping takes an Array for :index" do
    args = {:index => ["a", "b"], :type => "t", :body => "{}"}
    client.indices.put_mapping(args)
    client.indices.put_mapping({:index => "a,b", :type => "t", :body => "{}"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:index].should eq ["a", "b"]
  end

  it "cat.aliases takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.aliases(args)
    client.cat.aliases({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.allocation takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.allocation(args)
    client.cat.allocation({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.count takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.count(args)
    client.cat.count({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.fielddata takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.fielddata(args)
    client.cat.fielddata({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.health takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.health(args)
    client.cat.health({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.indices takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.indices(args)
    client.cat.indices({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.nodes takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.nodes(args)
    client.cat.nodes({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.pending_tasks takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.pending_tasks(args)
    client.cat.pending_tasks({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.recovery takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.recovery(args)
    client.cat.recovery({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.shards takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.shards(args)
    client.cat.shards({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.thread_pool takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.thread_pool(args)
    client.cat.thread_pool({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.aliases takes an Array for :name" do
    args = {:name => ["a", "b"]}
    client.cat.aliases(args)
    client.cat.aliases({:name => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:name].should eq ["a", "b"]
  end

  it "cat.fielddata takes an Array for :fields" do
    args = {:fields => ["a", "b"]}
    client.cat.fielddata(args)
    client.cat.fielddata({:fields => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:fields].should eq ["a", "b"]
  end

  it "cat.allocation takes an Array for :node_id" do
    args = {:node_id => ["a", "b"]}
    client.cat.allocation(args)
    client.cat.allocation({:node_id => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:node_id].should eq ["a", "b"]
  end

  it "snapshot.get takes an Array for :snapshot" do
    args = {:snapshot => ["a", "b"], :repository => "r"}
    client.snapshot.get(args)
    client.snapshot.get({:snapshot => "a,b", :repository => "r"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:snapshot].should eq ["a", "b"]
  end

  it "snapshot.delete takes an Array for :snapshot" do
    args = {:snapshot => ["a", "b"], :repository => "r"}
    client.snapshot.delete(args)
    client.snapshot.delete({:snapshot => "a,b", :repository => "r"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:snapshot].should eq ["a", "b"]
  end

  it "cat.component_templates takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.component_templates(args)
    client.cat.component_templates({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.master takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.master(args)
    client.cat.master({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.ml_data_frame_analytics takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.ml_data_frame_analytics(args)
    client.cat.ml_data_frame_analytics({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.ml_datafeeds takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.ml_datafeeds(args)
    client.cat.ml_datafeeds({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.ml_jobs takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.ml_jobs(args)
    client.cat.ml_jobs({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.ml_trained_models takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.ml_trained_models(args)
    client.cat.ml_trained_models({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.nodeattrs takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.nodeattrs(args)
    client.cat.nodeattrs({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.plugins takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.plugins(args)
    client.cat.plugins({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.repositories takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.repositories(args)
    client.cat.repositories({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.segments takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.segments(args)
    client.cat.segments({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.snapshots takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.snapshots(args)
    client.cat.snapshots({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.tasks takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.tasks(args)
    client.cat.tasks({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.templates takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.templates(args)
    client.cat.templates({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "cat.transforms takes an Array for :h" do
    args = {:h => ["a", "b"]}
    client.cat.transforms(args)
    client.cat.transforms({:h => "a,b"})
    sent(client.recorder.requests[0]).should eq sent(client.recorder.requests[1])
    args[:h].should eq ["a", "b"]
  end

  it "raises for an empty Array or a blank name in one" do
    empty = [] of String
    expect_raises(ArgumentError) { client.search({:index => empty}) }
    expect_raises(ArgumentError) { client.indices.refresh({:index => empty}) }
    expect_raises(ArgumentError) { client.indices.open({:index => empty}) }
    expect_raises(ArgumentError) { client.delete_by_query({:index => [""], :body => "{}"}) }
    expect_raises(ArgumentError) { client.snapshot.delete({:repository => "r", :snapshot => empty}) }
    client.recorder.requests.empty?.should be_true
  end

  it "sends a String :h encoded once in cat methods" do
    client.cat.aliases({:h => "*"})
    client.cat.allocation({:h => "*"})
    client.cat.component_templates({:h => "*"})
    client.cat.count({:h => "*"})
    client.cat.fielddata({:h => "*"})
    client.cat.health({:h => "*"})
    client.cat.indices({:h => "*"})
    client.cat.master({:h => "*"})
    client.cat.ml_data_frame_analytics({:h => "*"})
    client.cat.ml_datafeeds({:h => "*"})
    client.cat.ml_jobs({:h => "*"})
    client.cat.ml_trained_models({:h => "*"})
    client.cat.nodeattrs({:h => "*"})
    client.cat.pending_tasks({:h => "*"})
    client.cat.plugins({:h => "*"})
    client.cat.recovery({:h => "*"})
    client.cat.repositories({:h => "*"})
    client.cat.segments({:h => "*"})
    client.cat.shards({:h => "*"})
    client.cat.snapshots({:h => "*"})
    client.cat.tasks({:h => "*"})
    client.cat.templates({:h => "*"})
    client.cat.thread_pool({:h => "*"})
    client.cat.transforms({:h => "*"})
    client.recorder.requests.map(&.params["h"]).should eq ["*"] * 24
  end

  it "validates each comma-separated part of an Array element" do
    expect_raises(ArgumentError) { client.delete_by_query({:index => [","], :body => "{}"}) }
    expect_raises(ArgumentError) { client.update_by_query({:index => ["a,"], :body => "{}"}) }
    client.recorder.requests.should be_empty
  end

  it "rejects a blank String where a list is required" do
    ["", " ", ","].each do |value|
      expect_raises(ArgumentError) { client.snapshot.delete({:repository => "r", :snapshot => value}) }
      expect_raises(ArgumentError) { client.delete_by_query({:index => value, :body => "{}"}) }
    end
    client.recorder.requests.should be_empty
  end

  it "validates :index of indices.clear_cache" do
    expect_raises(ArgumentError) { client.indices.clear_cache({:index => nil}) }
    expect_raises(ArgumentError) { client.indices.clear_cache({:index => ""}) }
    expect_raises(ArgumentError) { client.indices.clear_cache({:index => [","]}) }
    client.recorder.requests.should be_empty
  end

  it "cat.indices, cat.recovery, cat.segments and async_search.submit take an Array for :index" do
    client.cat.indices({:index => ["a", "b"]})
    client.cat.recovery({:index => ["a", "b"]})
    client.cat.segments({:index => ["a", "b"]})
    client.async_search.submit({:index => ["a", "b"]})
    client.recorder.requests.map(&.path).should eq [
      "_cat/indices/a,b", "_cat/recovery/a,b", "_cat/segments/a,b", "a,b/_async_search",
    ]
  end

  it "cat.indices, cat.recovery, cat.segments and async_search.submit reject an empty Array or blank name for :index" do
    [[] of String, [""], ["a", " "]].each do |index|
      expect_raises(ArgumentError, "'index'") { client.cat.indices({:index => index}) }
      expect_raises(ArgumentError, "'index'") { client.cat.recovery({:index => index}) }
      expect_raises(ArgumentError, "'index'") { client.cat.segments({:index => index}) }
      expect_raises(ArgumentError, "'index'") { client.async_search.submit({:index => index}) }
    end
    client.recorder.requests.should be_empty
  end

  it "cat.indices, cat.recovery, cat.segments and async_search.submit cover all indices when :index is left out" do
    client.cat.indices
    client.cat.recovery
    client.cat.segments
    client.async_search.submit
    client.recorder.requests.map(&.path).should eq ["_cat/indices", "_cat/recovery", "_cat/segments", "_async_search"]
  end
end
