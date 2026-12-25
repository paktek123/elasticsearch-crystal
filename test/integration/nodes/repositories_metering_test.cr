require "../../spec_helper"

describe "Nodes: repositories metering" do
  client = Elasticsearch::Test.client

  it "gets the metering info and clears the archive" do
    client.nodes.get_repositories_metering_info({:node_id => "_all"}).as(JSON::Any)["nodes"].as_h
    client.nodes.clear_repositories_metering_archive({:node_id => "_all", :max_archive_version => 0}).as(JSON::Any)["nodes"].as_h
  end
end
