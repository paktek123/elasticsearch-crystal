require "../../spec_helper"

describe "Actions: script context and languages" do
  client = Elasticsearch::Test.client

  it "lists the script contexts" do
    response = client.get_script_context.as(JSON::Any)
    response["contexts"].as_a.map(&.["name"].as_s).should contain "score"
  end

  it "lists the script languages" do
    response = client.get_script_languages.as(JSON::Any)
    response["language_contexts"].as_a.map(&.["language"].as_s).should contain "painless"
  end
end
