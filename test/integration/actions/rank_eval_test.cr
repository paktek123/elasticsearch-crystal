require "../../spec_helper"

describe "Action: rank_eval" do
  client = Elasticsearch::Test.client
  index = "test_rank_eval"

  after_each do
    client.indices.delete({:index => index, :ignore => 404})
  end

  it "scores the ranking of a query" do
    client.index({:index => index, :type => "_doc", :id => "1", :refresh => true, :body => {"title" => "foo"}})

    response = client.rank_eval({:index => index, :body => {
      "requests" => [{
        "id"      => "q1",
        "request" => {"query" => {"match" => {"title" => "foo"}}},
        "ratings" => [{"_index" => index, "_id" => "1", "rating" => 1}],
      }],
      "metric" => {"precision" => {"k" => 1}},
    }}).as(JSON::Any)
    response["metric_score"].as_f.should eq 1.0
  end
end
