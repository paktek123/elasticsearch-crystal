require "../../spec_helper"

describe "Cat: transforms" do
  client = Elasticsearch::Test.client

  it "returns a table" do
    client.cat.transforms({:v => true}).as(String)
  end

  it "returns JSON" do
    client.cat.transforms({:format => "json"}).as(JSON::Any).as_a
  end
end
