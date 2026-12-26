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

  it "runs histogram, pipeline and composite aggregations" do
    client = Elasticsearch::Test.client
    index = "dsl_aggregation_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "genre" => {"type" => "keyword"},
        "year"  => {"type" => "integer"},
        "price" => {"type" => "integer"},
      }}}})
      [{"tech", 2021, 10}, {"tech", 2022, 20}, {"food", 2022, 5}].each_with_index do |(genre, year, price), i|
        client.index({:index => index, :type => "_doc", :id => i.to_s, :body => {"genre" => genre, "year" => year, "price" => price}})
      end
      client.indices.refresh({:index => index})

      per_year = A.histogram("year", interval: 1).aggs("sales", A.sum("price")).aggs("total", A.cumulative_sum("sales"))
      search = Elasticsearch::DSL::Search.new.size(0)
        .aggs("per_year", per_year)
        .aggs("best_year", A.max_bucket("per_year>sales"))
        .aggs("pairs", A.composite([{genre: A.terms("genre")}], size: 10))

      aggregations = client.search({:index => index, :body => search}).as(JSON::Any)["aggregations"]

      years = aggregations["per_year"]["buckets"].as_a
      years.map(&.["sales"]["value"].as_f).should eq [10.0, 25.0]
      years.map(&.["total"]["value"].as_f).should eq [10.0, 35.0]
      aggregations["best_year"]["value"].as_f.should eq 25.0
      pairs = aggregations["pairs"]["buckets"].as_a
      pairs.map(&.["key"]["genre"].as_s).should eq ["food", "tech"]
      pairs.map(&.["doc_count"].as_i).should eq [1, 2]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
