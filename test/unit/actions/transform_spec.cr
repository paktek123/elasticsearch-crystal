require "../support/fake_transport"

# Transform request construction: method, path, query params and body, no cluster needed.
describe "Transform (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_transform sends PUT with the body and query params" do
    client.transform.put_transform({:transform_id => "t1", :body => {"source" => {"index" => "a"}},
                                    :defer_validation => true, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_transform/t1"
    r.params.should eq({"defer_validation" => "true", "timeout" => "5s"})
    r.body.should eq %({"source":{"index":"a"}})
  end

  it "get_transform sends GET for all, one or several transforms" do
    client.transform.get_transform
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_transform"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.transform.get_transform({:transform_id => "t1", :allow_no_match => false, :from => 1,
                                    :size => 2, :exclude_generated => true})
    r = client.recorder.last
    r.path.should eq "_transform/t1"
    r.params.should eq({"allow_no_match" => "false", "from" => "1", "size" => "2", "exclude_generated" => "true"})

    client.transform.get_transform({:transform_id => ["a", "b"]})
    client.recorder.last.path.should eq "_transform/a,b"
  end

  it "update_transform sends POST with the body and query params" do
    client.transform.update_transform({:transform_id => "t1", :body => {"description" => "d"},
                                       :defer_validation => true, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_transform/t1/_update"
    r.params.should eq({"defer_validation" => "true", "timeout" => "5s"})
    r.body.should eq %({"description":"d"})
  end

  it "delete_transform sends DELETE with the query params" do
    client.transform.delete_transform({:transform_id => "t1", :force => true, :delete_dest_index => true, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_transform/t1"
    r.params.should eq({"force" => "true", "delete_dest_index" => "true", "timeout" => "5s"})
    r.body.should be_nil
  end

  it "preview_transform previews a body or an existing transform" do
    client.transform.preview_transform({:body => {"source" => {"index" => "a"}}, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_transform/_preview"
    r.params.should eq({"timeout" => "5s"})
    r.body.should eq %({"source":{"index":"a"}})

    client.transform.preview_transform({:transform_id => "t1"})
    r = client.recorder.last
    r.path.should eq "_transform/t1/_preview"
    r.body.should be_nil
  end

  it "percent-encodes the transform ID" do
    client.transform.delete_transform({:transform_id => "a/b?c"})
    client.recorder.last.path.should eq "_transform/a%2Fb%3Fc"
  end

  it "raises on missing or blank required arguments without sending a request" do
    body = {"description" => "d"}
    expect_raises(ArgumentError) { client.transform.put_transform({:body => body}) }
    expect_raises(ArgumentError) { client.transform.put_transform({:transform_id => "t1"}) }
    expect_raises(ArgumentError) { client.transform.update_transform({:body => body}) }
    expect_raises(ArgumentError) { client.transform.update_transform({:transform_id => "t1"}) }
    expect_raises(ArgumentError) { client.transform.delete_transform }
    expect_raises(ArgumentError) { client.transform.preview_transform }
    ["", "..", nil].each do |id|
      expect_raises(ArgumentError) { client.transform.put_transform({:transform_id => id, :body => body}) }
      expect_raises(ArgumentError) { client.transform.get_transform({:transform_id => id}) }
      expect_raises(ArgumentError) { client.transform.update_transform({:transform_id => id, :body => body}) }
      expect_raises(ArgumentError) { client.transform.delete_transform({:transform_id => id}) }
      expect_raises(ArgumentError) { client.transform.preview_transform({:transform_id => id}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "get_node_stats sends GET without params" do
    client.transform.get_node_stats
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_transform/_node_stats"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "upgrade_transforms sends POST, keeping dry_run false" do
    client.transform.upgrade_transforms({:dry_run => false, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_transform/_upgrade"
    r.params.should eq({"dry_run" => "false", "timeout" => "5s"})
    r.body.should be_nil
  end

  it "set_upgrade_mode sends POST, keeping enabled false" do
    client.transform.set_upgrade_mode({:enabled => false, :timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_transform/set_upgrade_mode"
    r.params.should eq({"enabled" => "false", "timeout" => "5s"})
    r.body.should be_nil
  end
end
