require "../../spec_helper"

describe "Indices: ResolveCluster" do
  client = Elasticsearch::Test.client
  index = "es-crystal-resolve-cluster"

  it "resolves a local index" do
    skip_unless_es(">= 8.13")
    client.indices.create({:index => index})
    response = client.indices.resolve_cluster({:name => index}).as(JSON::Any)
    response["(local)"]["matching_indices"].as_bool.should be_true
  end
end
