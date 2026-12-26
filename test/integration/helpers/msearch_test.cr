require "../../spec_helper"

describe Elasticsearch::Helpers::MSearch do
  it "gives each caller its own response or error" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "msearch_helper_test", :ignore => 404})
    begin
      client.indices.create({:index => "msearch_helper_test"})
      client.index({:index => "msearch_helper_test", :type => "_doc", :id => "1", :refresh => "true", :body => {"title" => "foo"}})
      msearch = Elasticsearch::Helpers::MSearch.new(client, index: "msearch_helper_test", operations: 2)
      results = Channel(JSON::Any | Exception).new(1)
      spawn do
        results.send(msearch.search({"index" => "msearch_helper_missing"}, {"query" => {"match_all" => {} of String => String}}))
      rescue ex
        results.send(ex)
      end
      found = msearch.search({} of String => String, {"query" => {"match" => {"title" => "foo"}}})
      found["hits"]["hits"][0]["_id"].as_s.should eq "1"
      results.receive.as(Elasticsearch::Helpers::MSearchItemError).status.should eq 404
      msearch.close
    ensure
      client.indices.delete({:index => "msearch_helper_test", :ignore => 404})
    end
  end

  it "gives an invalid search its error without failing the others" do
    client = Elasticsearch::Test.client
    msearch = Elasticsearch::Helpers::MSearch.new(client, operations: 2)
    results = Channel(JSON::Any | Exception).new(1)
    spawn do
      results.send(msearch.search({} of String => String, {"size" => -1}))
    rescue ex
      results.send(ex)
    end
    found = msearch.search({} of String => String, {"size" => 0})
    found["hits"]["hits"].as_a.should be_empty
    results.receive.as(Elasticsearch::ApiError).status.should eq 400
    msearch.close
  end
end
