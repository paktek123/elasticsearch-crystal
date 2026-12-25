require "../../spec_helper"

describe "Action: exists_source" do
  client = Elasticsearch::Test.client

  it "returns whether a document source exists" do
    client.index({:index => "test_index", :type => "_doc", :id => "1", :body => {"title" => "Test"}, :refresh => "true"})

    client.exists_source({:index => "test_index", :id => "1"}).should be_true
    client.exists_source({:index => "test_index", :id => "2"}).should be_false
    client.exists_source({:index => "missing_index", :id => "1"}).should be_false
  end
end
