require "../../spec_helper"

describe "Dangling indices" do
  client = Elasticsearch::Test.client

  it "lists dangling indices" do
    response = client.dangling_indices.list_dangling_indices.as(JSON::Any)
    response["dangling_indices"].as_a?.should_not be_nil
  end
end
