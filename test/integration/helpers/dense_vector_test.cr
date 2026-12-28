require "../../spec_helper"

describe "Elasticsearch::Helpers.pack_dense_vector" do
  # Elasticsearch before 9.3 only decodes hex strings.
  if Elasticsearch::Test.es_version?(">= 9.3")
    it "is indexed like the same vector sent as an array" do
      client = Elasticsearch::Test.client
      index = "dense_vector_pack_test"
      client.indices.delete({:index => index, :ignore => 404})
      client.indices.create({:index => index, :body => {
        "mappings" => {"properties" => {
          "vec" => {"type" => "dense_vector", "dims" => 3, "similarity" => "cosine"},
        }},
      }})
      vector = [0.5, 10, 6]
      actions = [
        Elasticsearch::Helpers::BulkAction.new("index", id: "array", source: {"vec" => vector}),
        Elasticsearch::Helpers::BulkAction.new("index", id: "packed",
          source: {"vec" => Elasticsearch::Helpers.pack_dense_vector(vector)}),
      ]
      indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: index, refresh: "true")
      indexer.run(actions).success_count.should eq 2

      response = client.search({:index => index, :body => {
        "knn" => {"field" => "vec", "query_vector" => [1, 2, 3], "k" => 2, "num_candidates" => 10},
      }}).as(JSON::Any)
      hits = response["hits"]["hits"].as_a
      hits.map(&.["_id"].as_s).sort!.should eq ["array", "packed"]
      hits[0]["_score"].should eq hits[1]["_score"]
    end
  else
    pending "is indexed like the same vector sent as an array (needs Elasticsearch 9.3+)" { }
  end
end
