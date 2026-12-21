require "../support/fake_transport"

# ILM request construction: method, path, query params and body, no cluster needed.
describe "ILM (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_lifecycle sends PUT with the policy as body and keeps :body out of the params" do
    client.ilm.put_lifecycle({:policy => "p1", :body => {"policy" => {"phases" => {} of String => String}}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_ilm/policy/p1"
    r.params.has_key?("body").should be_false
    r.body.should eq %({"policy":{"phases":{}}})
  end

  it "get_lifecycle without :policy lists all policies" do
    client.ilm.get_lifecycle
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_ilm/policy"
  end

  it "delete_lifecycle hands :ignore to the transport, which consumes it" do
    client.ilm.delete_lifecycle({:policy => "p1", :ignore => "404"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_ilm/policy/p1"
    r.params["ignore"].should eq "404"
  end

  it "explain_lifecycle accepts a list of indices" do
    client.ilm.explain_lifecycle({:index => ["a", "b"], :only_errors => true})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "a,b/_ilm/explain"
    r.params["only_errors"].should eq "true"
  end

  it "remove_policy and retry accept a list of indices" do
    client.ilm.remove_policy({:index => ["a", "b"]})
    client.recorder.last.method.should eq "POST"
    client.recorder.last.path.should eq "a,b/_ilm/remove"
    client.ilm.retry({:index => "a"})
    client.recorder.last.path.should eq "a/_ilm/retry"
  end

  it "percent-encodes policy and index names in the path" do
    client.ilm.get_lifecycle({:policy => "x?foo=bar"})
    client.recorder.last.path.should eq "_ilm/policy/x%3Ffoo%3Dbar"
    client.ilm.delete_lifecycle({:policy => "a/../b"})
    client.recorder.last.path.should eq "_ilm/policy/a%2F..%2Fb"
    client.ilm.remove_policy({:index => ["a/b", "logs-*"]})
    client.recorder.last.path.should eq "a%2Fb,logs-*/_ilm/remove"
  end

  it "rejects '.' and '..' as policy or index names" do
    expect_raises(ArgumentError) { client.ilm.get_lifecycle({:policy => ".."}) }
    expect_raises(ArgumentError) { client.ilm.delete_lifecycle({:policy => "."}) }
    expect_raises(ArgumentError) { client.ilm.remove_policy({:index => [".."]}) }
    expect_raises(ArgumentError) { client.ilm.explain_lifecycle({:index => ".."}) }
  end

  it "move_to_step rejects a list of indices with ArgumentError" do
    expect_raises(ArgumentError) do
      client.ilm.move_to_step({:index => ["a", "b"], :body => {"current_step" => {"phase" => "new"}}})
    end
  end

  it "move_to_step sends POST with the body and no :body param" do
    client.ilm.move_to_step({:index => "a", :body => {"current_step" => {"phase" => "new"}}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ilm/move/a"
    r.params.has_key?("body").should be_false
    r.body.should eq %({"current_step":{"phase":"new"}})
  end

  it "get_status, start and stop use the spec methods and paths" do
    client.ilm.get_status
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_ilm/status"
    client.ilm.start
    client.recorder.last.method.should eq "POST"
    client.recorder.last.path.should eq "_ilm/start"
    client.ilm.stop
    client.recorder.last.path.should eq "_ilm/stop"
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.ilm.get_status({:master_timeout => "1s"}) }
    expect_raises(ArgumentError) { client.ilm.retry({:index => "a", :timeout => "1s"}) }
  end

  it "migrate_to_data_tiers sends :dry_run and :master_timeout as query params" do
    client.ilm.migrate_to_data_tiers({:dry_run => "true", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_ilm/migrate_to_data_tiers"
    r.params["dry_run"].should eq "true"
    r.params["master_timeout"].should eq "5s"
    expect_raises(ArgumentError) { client.ilm.migrate_to_data_tiers({:bogus => true}) }
    client.ilm.migrate_to_data_tiers
    client.recorder.last.params.empty?.should be_true
  end
end
