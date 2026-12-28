require "../../spec_helper"

private alias Q = Elasticsearch::DSL::Q
private alias R = Elasticsearch::DSL::R

describe Elasticsearch::DSL::R do
  it "runs standard and knn retrievers" do
    client = Elasticsearch::Test.client
    index = "dsl_retriever_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "title" => {"type" => "text"},
        "genre" => {"type" => "keyword"},
        "vec"   => {"type" => "dense_vector", "dims" => 3, "index" => true, "similarity" => "l2_norm"},
      }}}})
      [{"crystal guide", "tech", [1.0, 0.0, 0.0]}, {"crystal tales", "fiction", [0.0, 1.0, 0.0]}].each_with_index do |(title, genre, vec), i|
        client.index({:index => index, :id => i.to_s, :body => {"title" => title, "genre" => genre, "vec" => vec}})
      end
      client.indices.refresh({:index => index})

      {
        R.standard(Q.match("title", "crystal"), filter: Q.term("genre", "fiction")) => ["1"],
        R.knn("vec", [0.1, 0.9, 0.0], k: 1, num_candidates: 2)                      => ["1"],
      }.each do |retriever, ids|
        search = Elasticsearch::DSL::Search.new.retriever(retriever)
        response = client.search({:index => index, :body => search}).as(JSON::Any)
        response["hits"]["hits"].as_a.map(&.["_id"].as_s).should eq ids
      end
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
