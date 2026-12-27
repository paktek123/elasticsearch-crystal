require "../../spec_helper"

describe "Transform: admin" do
  client = Elasticsearch::Test.client

  it "gets the node statistics" do
    client.transform.get_node_stats.as(JSON::Any)["total"].as_h.should_not be_empty
  end

  it "reports what an upgrade would do" do
    response = client.transform.upgrade_transforms({:dry_run => true}).as(JSON::Any)
    response["needs_update"].as_i.should eq 0
  end

  it "turns upgrade mode on and off" do
    begin
      client.transform.set_upgrade_mode({:enabled => true}).as(JSON::Any)["acknowledged"].as_bool.should be_true
    ensure
      client.transform.set_upgrade_mode({:enabled => false}).as(JSON::Any)["acknowledged"].as_bool.should be_true
    end
  end
end
