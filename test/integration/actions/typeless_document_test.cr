require "../../spec_helper"

describe "Action: typeless document APIs" do
  client = Elasticsearch::Test.client

  after_each do
    client.indices.delete({:index => "test_typeless", :ignore => 404})
  end

  it "indexes without :id and :type, then gets, checks and deletes the document" do
    created = client.index({:index => "test_typeless", :body => {"title" => "Test"}}).as(JSON::Any)
    id = created["_id"].as_s

    client.get({:index => "test_typeless", :id => id}).as(JSON::Any)["_source"]["title"].as_s.should eq "Test"
    client.exists({:index => "test_typeless", :id => id}).should be_true
    client.delete({:index => "test_typeless", :id => id}).as(JSON::Any)["result"].as_s.should eq "deleted"
    client.exists({:index => "test_typeless", :id => id}).should be_false
  end
end
