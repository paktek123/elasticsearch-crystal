require "../../spec_helper"

describe "Fleet APIs" do
  client = Elasticsearch::Test.client
  index = "es-crystal-fleet-index"

  it "returns the global checkpoints of a fresh index" do
    client.indices.create({:index => index})

    response = client.fleet.global_checkpoints({:index => index}).as(JSON::Any)
    response["global_checkpoints"].as_a.size.should eq 1
    response["timed_out"].as_bool.should be_false
  end

  it "searches once the checkpoints are visible" do
    client.indices.create({:index => index})
    client.index({:index => index, :type => "_doc", :id => "1", :refresh => true, :body => {"title" => "fleet"}})
    checkpoints = client.fleet.global_checkpoints({:index => index}).as(JSON::Any)["global_checkpoints"].as_a.map(&.as_i64)

    response = client.fleet.search({:index => index, :wait_for_checkpoints => checkpoints,
                                    :body => {"query" => {"match_all" => {} of String => String}}}).as(JSON::Any)
    response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ["1"]

    response = client.fleet.msearch({:index => index, :wait_for_checkpoints => checkpoints, :body => [
      {} of String => String, {"query" => {"match_all" => {} of String => String}},
    ]}).as(JSON::Any)
    response["responses"][0]["hits"]["hits"].as_a.size.should eq 1
  end
end
