require "../../spec_helper"

# Counts a few known words, so that similar texts get similar vectors without a model.
private class WordCountEmbeddings
  include Elasticsearch::Helpers::EmbeddingService

  def embed_documents(texts : Array(String)) : Array(Array(Float64))
    texts.map { |text| embed_query(text) }
  end

  def embed_query(text : String) : Array(Float64)
    words = text.split
    # The last dimension keeps the vector non-zero, which cosine similarity requires.
    ["fox", "car", "tree"].map { |word| words.count(word).to_f } << 0.1
  end
end

private TEXTS    = ["fox fox", "car", "tree fox"]
private METADATA = [{"kind" => "animal"}, {"kind" => "vehicle"}, {"kind" => "plant"}]
private IDS      = ["a/1", "b 2", "c?3"]

private def ids_of(hits)
  hits.map { |hit| hit["_id"].as_s }
end

private def exercise(store : Elasticsearch::Helpers::VectorStore)
  store.add_texts(TEXTS, metadata: METADATA, ids: IDS).should eq IDS
  # A second call reuses the index and replaces by id.
  store.add_texts(["car"], metadata: [{"kind" => "vehicle"}], ids: ["b 2"])

  hits = store.search("fox", k: 2)
  ids_of(hits).first.should eq "a/1"
  hits.first["_source"]["text_field"].as_s.should eq "fox fox"
  hits.first["_source"]["metadata"]["kind"].as_s.should eq "animal"
  hits.first["_source"]["vector_field"]?.should be_nil

  filtered = store.search("fox", k: 3, filter: {"term" => {"metadata.kind.keyword" => "plant"}})
  ids_of(filtered).should eq ["c?3"]

  store.delete(["a/1", "missing"]).should eq 1
  ids_of(store.search("fox", k: 3)).includes?("a/1").should be_false

  store.delete(filter: {"term" => {"metadata.kind.keyword" => "vehicle"}}).should eq 1
  ids_of(store.search("fox car tree", k: 3)).should eq ["c?3"]
end

describe "Elasticsearch::Helpers::VectorStore" do
  it "adds, searches and deletes with dense vectors" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_dense", :ignore => 404})
    exercise(Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_dense",
      strategy: Elasticsearch::Helpers::DenseVectorStrategy.new, embedding_service: WordCountEmbeddings.new))
  end

  it "adds, searches and deletes with BM25" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_bm25", :ignore => 404})
    exercise(Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_bm25",
      strategy: Elasticsearch::Helpers::BM25Strategy.new(k1: 1.2, b: 0.75)))
  end

  it "ranks by exact similarity with script_score, for each similarity" do
    client = Elasticsearch::Test.client
    Elasticsearch::Helpers::DenseVectorStrategy::SIMILARITIES.each do |similarity|
      index = "vector_store_script_#{similarity}"
      client.indices.delete({:index => index, :ignore => 404})
      store = Elasticsearch::Helpers::VectorStore.new(client, index: index,
        strategy: Elasticsearch::Helpers::DenseVectorScriptScoreStrategy.new(similarity: similarity),
        embedding_service: WordCountEmbeddings.new)
      store.add_texts(TEXTS, metadata: METADATA, ids: IDS)

      ids_of(store.search("fox fox", k: 3)).should eq ["a/1", "c?3", "b 2"]
      filtered = store.search("fox fox", k: 3, filter: {"term" => {"metadata.kind.keyword" => "plant"}})
      ids_of(filtered).should eq ["c?3"]
    end
  end

  it "maps metadata fields and applies index settings" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_mapped", :ignore => 404})
    store = Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_mapped",
      strategy: Elasticsearch::Helpers::BM25Strategy.new(k1: 1.2, b: 0.75),
      metadata_mappings: {"kind" => {"type" => "keyword"}}, index_settings: {"number_of_replicas" => 0})
    store.add_texts(TEXTS, metadata: METADATA, ids: IDS)

    ids_of(store.search("fox", k: 3, filter: {"term" => {"metadata.kind" => "plant"}})).should eq ["c?3"]
  end

  it "adds and searches with precomputed vectors only" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_vectors", :ignore => 404})
    store = Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_vectors",
      strategy: Elasticsearch::Helpers::DenseVectorStrategy.new)
    store.add_texts(["x", "y"], ids: ["x", "y"], vectors: [[1.0, 0.0], [0.0, 1.0]])

    ids_of(store.search(query_vector: [0.1, 0.9], k: 2)).should eq ["y", "x"]
  end

  it "skips a near-duplicate with maximal marginal relevance" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_mmr", :ignore => 404})
    store = Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_mmr",
      strategy: Elasticsearch::Helpers::DenseVectorStrategy.new)
    store.add_texts(["fox", "fox again", "car"], ids: ["1", "2", "3"],
      vectors: [[0.9, 0.44], [0.9, 0.45], [0.5, -0.87]])

    query_vector = [1.0, 0.0]
    ids_of(store.max_marginal_relevance_search(query_vector: query_vector, k: 2, lambda_mult: 1)).should eq ["1", "2"]
    hits = store.max_marginal_relevance_search(query_vector: query_vector, k: 2, lambda_mult: 0.3)
    ids_of(hits).should eq ["1", "3"]
    hits.first["_source"]["vector_field"]?.should be_nil
    hits.first["fields"]?.should be_nil
  end

  # RRF needs a paid or trial license; CI runs on a basic one.
  it "runs hybrid search, or reports that the license does not allow it" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "vector_store_hybrid", :ignore => 404})
    store = Elasticsearch::Helpers::VectorStore.new(client, index: "vector_store_hybrid",
      strategy: Elasticsearch::Helpers::DenseVectorStrategy.new(hybrid: true),
      embedding_service: WordCountEmbeddings.new)
    store.add_texts(TEXTS, metadata: METADATA, ids: IDS)
    begin
      ids_of(store.search("fox", k: 2)).first.should eq "a/1"
    rescue ex : Elasticsearch::ApiError
      ex.message.to_s.downcase.should contain("license")
    end
  end
end
