require "../support/fake_transport"

# Request construction for the snapshot APIs, no cluster needed.
describe "Snapshot APIs (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "snapshot.clone sends PUT with the indices body" do
    client.snapshot.clone({:repository => "r", :snapshot => "s 1", :target_snapshot => "t/2",
                           :master_timeout => "1m", :body => {"indices" => "a,b"}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_snapshot/r/s%201/_clone/t%2F2"
    r.params.should eq({"master_timeout" => "1m"})
    r.body.should eq %({"indices":"a,b"})
  end

  it "snapshot.clone requires every path part and the body" do
    args = {:repository => "r", :snapshot => "s", :target_snapshot => "t", :body => {"indices" => "a"}}
    args.each_key do |key|
      expect_raises(ArgumentError, key.to_s) { client.snapshot.clone(args.reject(key)) }
    end
    expect_raises(ArgumentError) { client.snapshot.clone(args.merge({:target_snapshot => ".."})) }
    client.recorder.requests.should be_empty
  end

  it "snapshot.cleanup_repository sends POST" do
    client.snapshot.cleanup_repository({:repository => "r", :timeout => "1m"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_snapshot/r/_cleanup"
    r.params.should eq({"timeout" => "1m"})
    r.body.should be_nil
  end

  it "snapshot.repository_analyze sends its query params" do
    query = {:blob_count => 10, :check_overwrite_protection => false, :concurrency => 2, :detailed => true,
             :early_read_node_count => 1, :max_blob_size => "1mb", :max_total_data_size => "10mb",
             :rare_action_probability => 0.5, :rarely_abort_writes => false, :read_node_count => 1,
             :register_operation_count => 3, :seed => 42, :timeout => "2m"}
    client.snapshot.repository_analyze(query.merge({:repository => "r"}))
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_snapshot/r/_analyze"
    r.params.should eq(query.to_h.transform_keys(&.to_s).transform_values(&.to_s))
    r.body.should be_nil
  end

  it "snapshot.repository_verify_integrity sends its query params" do
    query = {:blob_thread_pool_concurrency => 1, :index_snapshot_verification_concurrency => 1,
             :index_verification_concurrency => 1, :max_bytes_per_sec => "1mb", :max_failed_shard_snapshots => 5,
             :meta_thread_pool_concurrency => 1, :snapshot_verification_concurrency => 1, :verify_blob_contents => true}
    client.snapshot.repository_verify_integrity(query.merge({:repository => "r"}))
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_snapshot/r/_verify_integrity"
    r.params.should eq(query.to_h.transform_keys(&.to_s).transform_values(&.to_s))
  end

  it "repository actions reject a missing or unsafe repository and unknown params" do
    expect_raises(ArgumentError) { client.snapshot.cleanup_repository }
    expect_raises(ArgumentError) { client.snapshot.repository_analyze }
    expect_raises(ArgumentError) { client.snapshot.repository_verify_integrity }
    expect_raises(ArgumentError) { client.snapshot.cleanup_repository({:repository => ".."}) }
    expect_raises(ArgumentError) { client.snapshot.repository_analyze({:repository => ""}) }
    expect_raises(ArgumentError) { client.snapshot.repository_verify_integrity({:repository => "a/b"}) }
    expect_raises(ArgumentError) { client.snapshot.repository_analyze({:repository => "r", :bogus => 1}) }
    client.recorder.requests.should be_empty
  end

  it "snapshot.get accepts the pagination, sorting and detail params" do
    query = {:after => "token", :from_sort_value => "snap", :ignore_unavailable => true, :include_repository => false,
             :index_details => true, :index_names => false, :master_timeout => "1m", :offset => 1, :order => "desc",
             :size => 5, :slm_policy_filter => "_none", :sort => "name", :state => "SUCCESS", :verbose => true}
    client.snapshot.get(query.merge({:repository => "r", :snapshot => "_all"}))
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_snapshot/r/_all"
    r.params.should eq(query.to_h.transform_keys(&.to_s).transform_values(&.to_s))
  end
end
