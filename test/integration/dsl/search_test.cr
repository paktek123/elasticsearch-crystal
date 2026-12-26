require "../../spec_helper"

private alias Q = Elasticsearch::DSL::Q
private alias A = Elasticsearch::DSL::A

describe Elasticsearch::DSL::Search do
  it "runs a built search" do
    client = Elasticsearch::Test.client
    index = "dsl_search_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title" => {"type" => "text"},
        "genre" => {"type" => "keyword"},
        "year"  => {"type" => "integer"},
      }}}})
      [{"crystal guide", "tech", 2021}, {"crystal tales", "fiction", 2023},
       {"crystal cookbook", "food", 2022}, {"ruby guide", "tech", 2019}].each_with_index do |(title, genre, year), i|
        client.index({:index => index, :type => "_doc", :id => i.to_s, :body => {"title" => title, "genre" => genre, "year" => year}})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new
        .query(Q.match("title", "crystal") | Q.term("genre", "tech"))
        .filter(Q.range("year", gte: 2020))
        .exclude(Q.ids(["2"]))
        .sort("-year")
        .source(["title"])
        .size(10)
        .aggs("genres", A.terms("genre").aggs("latest", A.max("year")))

      response = client.search({:index => index, :body => search}).as(JSON::Any)

      response["hits"]["hits"].as_a.map(&.["_source"]["title"].as_s).should eq ["crystal tales", "crystal guide"]
      buckets = response["aggregations"]["genres"]["buckets"].as_a
      buckets.map(&.["key"].as_s).sort.should eq ["fiction", "tech"]
      buckets.map(&.["latest"]["value"].as_f).sort.should eq [2021.0, 2023.0]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
