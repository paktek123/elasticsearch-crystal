require "../../spec_helper"

describe "Cat: component_templates" do
  client = Elasticsearch::Test.client

  it "returns a table" do
    client.cat.component_templates({:v => true}).as(String)
  end

  it "returns JSON" do
    client.cat.component_templates({:format => "json"}).as(JSON::Any).as_a
  end
end
