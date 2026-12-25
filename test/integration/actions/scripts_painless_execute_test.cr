require "../../spec_helper"

describe "Action: scripts_painless_execute" do
  client = Elasticsearch::Test.client

  it "runs a script" do
    response = client.scripts_painless_execute({:body => {"script" => {"source" => "1 + 1"}}}).as(JSON::Any)
    response["result"].as_s.should eq "2"
  end
end
