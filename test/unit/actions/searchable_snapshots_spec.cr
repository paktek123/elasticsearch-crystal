require "../support/fake_transport"

# Searchable snapshots request construction: method, path, query params and body, no cluster needed.
describe "Searchable snapshots (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "mount posts the body to _mount with its query params" do
    client.searchable_snapshots.mount({:repository => "my repo", :snapshot => "a/b", :storage => "shared_cache",
                                       :wait_for_completion => true, :master_timeout => "5s",
                                       :body => {"index" => "logs"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_snapshot/my%20repo/a%2Fb/_mount"
    r.params.should eq({"storage" => "shared_cache", "wait_for_completion" => "true", "master_timeout" => "5s"})
    r.body.should eq %({"index":"logs"})
  end

  it "mount requires :repository, :snapshot and :body" do
    body = {"index" => "logs"}
    expect_raises(ArgumentError) { client.searchable_snapshots.mount({:snapshot => "s", :body => body}) }
    expect_raises(ArgumentError) { client.searchable_snapshots.mount({:repository => "r", :body => body}) }
    expect_raises(ArgumentError) { client.searchable_snapshots.mount({:repository => "r", :snapshot => "s"}) }
    client.recorder.requests.should be_empty
  end

  it "stats gets all indices, or the given ones" do
    client.searchable_snapshots.stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_searchable_snapshots/stats"
    r.params.should be_empty

    client.searchable_snapshots.stats({:index => ["a", "b"], :level => "shards"})
    r = client.recorder.last
    r.path.should eq "a,b/_searchable_snapshots/stats"
    r.params.should eq({"level" => "shards"})
  end

  it "cache_stats gets all nodes, or the given ones" do
    client.searchable_snapshots.cache_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_searchable_snapshots/cache/stats"

    client.searchable_snapshots.cache_stats({:node_id => "n1,n2"})
    r = client.recorder.last
    r.path.should eq "_searchable_snapshots/n1,n2/cache/stats"
    r.params.should be_empty
  end

  it "clear_cache posts for all indices, or the given ones" do
    client.searchable_snapshots.clear_cache
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_searchable_snapshots/cache/clear"
    r.body.should be_nil

    client.searchable_snapshots.clear_cache({:index => "logs", :expand_wildcards => "all",
                                             :allow_no_indices => true, :ignore_unavailable => true})
    r = client.recorder.last
    r.path.should eq "logs/_searchable_snapshots/cache/clear"
    r.params.should eq({"expand_wildcards" => "all", "allow_no_indices" => "true", "ignore_unavailable" => "true"})
  end

  it "rejects a blank :index or :node_id instead of targeting everything" do
    expect_raises(ArgumentError) { client.searchable_snapshots.clear_cache({:index => ""}) }
    expect_raises(ArgumentError) { client.searchable_snapshots.stats({:index => ""}) }
    expect_raises(ArgumentError) { client.searchable_snapshots.cache_stats({:node_id => ""}) }
    client.recorder.requests.should be_empty
  end
end
