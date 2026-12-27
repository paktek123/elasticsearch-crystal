require "../support/fake_transport"

# Calls the block twice with one hash: both requests must match and the hash must not change.
private def check_reuse(client, args, &)
  before = args.dup
  yield args
  yield args
  args.should eq before
  first, second = client.recorder.requests.last(2)
  second.should eq first
end

describe "APIs do not modify the caller's arguments hash (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "count" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.count(a) }
  end

  it "cat.count" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cat.count(a) }
  end

  it "cat.indices" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cat.indices(a) }
  end

  it "cat.recovery" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cat.recovery(a) }
  end

  it "cat.segments" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cat.segments(a) }
  end

  it "cat.shards" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cat.shards(a) }
  end

  it "cluster.health" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.cluster.health(a) }
  end

  it "ccr.follow" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.follow(a) }
  end

  it "ccr.follow_info" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.follow_info(a) }
  end

  it "ccr.follow_stats" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.follow_stats(a) }
  end

  it "ccr.forget_follower" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.forget_follower(a) }
  end

  it "ccr.pause_follow" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.pause_follow(a) }
  end

  it "ccr.resume_follow" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.resume_follow(a) }
  end

  it "ccr.unfollow" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ccr.unfollow(a) }
  end

  it "ilm.explain_lifecycle" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ilm.explain_lifecycle(a) }
  end

  it "ilm.move_to_step" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ilm.move_to_step(a) }
  end

  it "ilm.remove_policy" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ilm.remove_policy(a) }
  end

  it "ilm.retry" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.ilm.retry(a) }
  end

  it "indices.disk_usage" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.indices.disk_usage(a) }
  end

  it "indices.field_usage_stats" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.indices.field_usage_stats(a) }
  end

  it "indices.reload_search_analyzers" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.indices.reload_search_analyzers(a) }
  end

  it "indices.analyze" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.indices.analyze(a) }
  end

  it "indices.clear_cache" do
    args = {:index => "i", :body => "{}"}
    check_reuse(client, args) { |a| client.indices.clear_cache(a) }
  end

  it "open_point_in_time" do
    check_reuse(client, {:index => "i", :keep_alive => "1m"}) { |a| client.open_point_in_time(a) }
  end

  it "termvectors" do
    check_reuse(client, {:index => "i", :id => "1"}) { |a| client.termvectors(a) }
  end

  it "mtermvectors" do
    check_reuse(client, {:index => "i", :ids => "1"}) { |a| client.mtermvectors(a) }
  end

  it "bulk" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.bulk(a) }
  end

  it "indices.create" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.indices.create(a) }
  end

  it "cat.aliases" do
    check_reuse(client, {:name => "a"}) { |a| client.cat.aliases(a) }
  end

  it "cat.allocation" do
    check_reuse(client, {:node_id => "n"}) { |a| client.cat.allocation(a) }
  end

  it "cat.component_templates" do
    check_reuse(client, {:name => "a"}) { |a| client.cat.component_templates(a) }
  end

  it "cat.fielddata" do
    check_reuse(client, {:fields => "f"}) { |a| client.cat.fielddata(a) }
  end

  it "cat.ml_data_frame_analytics" do
    check_reuse(client, {:id => "a"}) { |a| client.cat.ml_data_frame_analytics(a) }
  end

  it "cat.ml_datafeeds" do
    check_reuse(client, {:datafeed_id => "a"}) { |a| client.cat.ml_datafeeds(a) }
  end

  it "cat.ml_jobs" do
    check_reuse(client, {:job_id => "a"}) { |a| client.cat.ml_jobs(a) }
  end

  it "cat.ml_trained_models" do
    check_reuse(client, {:model_id => "a"}) { |a| client.cat.ml_trained_models(a) }
  end

  it "cat.snapshots" do
    check_reuse(client, {:repository => "r"}) { |a| client.cat.snapshots(a) }
  end

  it "cat.templates" do
    check_reuse(client, {:name => "a"}) { |a| client.cat.templates(a) }
  end

  it "cat.thread_pool" do
    check_reuse(client, {:thread_pool_patterns => "a"}) { |a| client.cat.thread_pool(a) }
  end

  it "cat.transforms" do
    check_reuse(client, {:transform_id => "a"}) { |a| client.cat.transforms(a) }
  end

  it "clear_scroll" do
    check_reuse(client, {:scroll_id => "s"}) { |a| client.clear_scroll(a) }
  end

  it "scroll" do
    check_reuse(client, {:scroll_id => "s", :scroll => "1m"}) { |a| client.scroll(a) }
  end

  it "cluster.info" do
    check_reuse(client, {:target => "http"}) { |a| client.cluster.info(a) }
  end

  it "ilm.delete_lifecycle" do
    check_reuse(client, {:policy => "p"}) { |a| client.ilm.delete_lifecycle(a) }
  end

  it "ilm.get_lifecycle" do
    check_reuse(client, {:policy => "p"}) { |a| client.ilm.get_lifecycle(a) }
  end

  it "ilm.migrate_to_data_tiers" do
    check_reuse(client, {:body => "{}"}) { |a| client.ilm.migrate_to_data_tiers(a) }
  end

  it "ilm.put_lifecycle" do
    check_reuse(client, {:policy => "p", :body => "{}"}) { |a| client.ilm.put_lifecycle(a) }
  end

  it "nodes.info" do
    check_reuse(client, {:node_id => "n", :metric => "jvm"}) { |a| client.nodes.info(a) }
  end

  it "nodes.reload_secure_settings" do
    check_reuse(client, {:node_id => "n"}) { |a| client.nodes.reload_secure_settings(a) }
  end

  it "nodes.usage" do
    check_reuse(client, {:node_id => "n", :metric => "_all"}) { |a| client.nodes.usage(a) }
  end

  it "searchable_snapshots.mount" do
    check_reuse(client, {:repository => "r", :snapshot => "s", :body => "{}"}) { |a| client.searchable_snapshots.mount(a) }
  end

  it "snapshot.cleanup_repository" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.cleanup_repository(a) }
  end

  it "snapshot.clone" do
    check_reuse(client, {:repository => "r", :snapshot => "s", :target_snapshot => "t", :body => "{}"}) { |a| client.snapshot.clone(a) }
  end

  it "snapshot.create" do
    check_reuse(client, {:repository => "r", :snapshot => "s"}) { |a| client.snapshot.create(a) }
  end

  it "snapshot.create_repository" do
    check_reuse(client, {:repository => "r", :body => "{}"}) { |a| client.snapshot.create_repository(a) }
  end

  it "snapshot.delete" do
    check_reuse(client, {:repository => "r", :snapshot => "s"}) { |a| client.snapshot.delete(a) }
  end

  it "snapshot.delete_repository" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.delete_repository(a) }
  end

  it "snapshot.get" do
    check_reuse(client, {:repository => "r", :snapshot => "s"}) { |a| client.snapshot.get(a) }
  end

  it "snapshot.get_repository" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.get_repository(a) }
  end

  it "snapshot.repository_analyze" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.repository_analyze(a) }
  end

  it "snapshot.repository_verify_integrity" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.repository_verify_integrity(a) }
  end

  it "snapshot.restore" do
    check_reuse(client, {:repository => "r", :snapshot => "s"}) { |a| client.snapshot.restore(a) }
  end

  it "snapshot.status" do
    check_reuse(client, {:repository => "r", :snapshot => "s"}) { |a| client.snapshot.status(a) }
  end

  it "snapshot.verify_repository" do
    check_reuse(client, {:repository => "r"}) { |a| client.snapshot.verify_repository(a) }
  end

  it "msearch" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.msearch(a) }
  end

  it "search_mvt" do
    check_reuse(client, {:index => "i", :field => "f", :zoom => "1", :x => "2", :y => "3", :body => "{}"}) { |a| client.search_mvt(a) }
  end

  it "search_template" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.search_template(a) }
  end

  it "search" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.search(a) }
  end

  it "msearch_template" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.msearch_template(a) }
  end

  it "cluster.state" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.cluster.state(a) }
  end

  it "indices.downsample" do
    check_reuse(client, {:index => "i", :target_index => "t", :body => "{}"}) { |a| client.indices.downsample(a) }
  end

  it "indices.shrink" do
    check_reuse(client, {:index => "i", :target => "t", :body => "{}"}) { |a| client.indices.shrink(a) }
  end

  it "indices.clone" do
    check_reuse(client, {:index => "i", :target => "t", :body => "{}"}) { |a| client.indices.clone(a) }
  end

  it "indices.split" do
    check_reuse(client, {:index => "i", :target => "t", :body => "{}"}) { |a| client.indices.split(a) }
  end

  it "indices.add_block" do
    check_reuse(client, {:index => "i", :block => "write", :body => "{}"}) { |a| client.indices.add_block(a) }
  end

  it "indices.remove_block" do
    check_reuse(client, {:index => "i", :block => "write", :body => "{}"}) { |a| client.indices.remove_block(a) }
  end

  it "graph.explore" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.graph.explore(a) }
  end

  it "async_search.submit" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.async_search.submit(a) }
  end

  it "fleet.global_checkpoints" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.fleet.global_checkpoints(a) }
  end

  it "fleet.search" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.fleet.search(a) }
  end

  it "fleet.msearch" do
    check_reuse(client, {:index => "i", :body => "{}"}) { |a| client.fleet.msearch(a) }
  end
end
