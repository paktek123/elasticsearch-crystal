require "../spec_helper_base"
require "./support/fake_transport"

private alias Response = Elasticsearch::API::Common::Response
private alias Helpers = Elasticsearch::Helpers

private def reply(body : String = "{}", status : Int32 = 200) : Response
  Response.new(status, JSON.parse(body), HTTP::Headers.new)
end

# Answers each request with the next queued reply, raising queued errors.
private class ScriptedRecorder < Elasticsearch::Test::Recorder
  getter replies = [] of Response | Exception

  def record(method, path, params, body, headers = nil, ndjson = false, retry = true)
    super
    case next_reply = replies.shift?
    when Exception then raise next_reply
    when Response  then next_reply
    else                raise "unexpected request: #{method} #{path}"
    end
  end
end

private class ScriptedClient < Elasticsearch::Test::FakeClient
  getter script : ScriptedRecorder

  def initialize(@script = ScriptedRecorder.new)
    super()
    @recorder = @script
  end
end

private class FixedEmbeddings
  include Elasticsearch::Helpers::EmbeddingService

  property documents : Array(Array(Float64))?

  def embed_documents(texts : Array(String)) : Array(Array(Float64))
    documents || texts.map { |text| embed_query(text) }
  end

  def embed_query(text : String) : Array(Float64)
    [text.size.to_f, 1.0]
  end
end

private def dense_store(client, strategy = Helpers::DenseVectorStrategy.new, embeddings = FixedEmbeddings.new)
  Helpers::VectorStore.new(client, index: "docs", strategy: strategy, embedding_service: embeddings)
end

private def bm25_store(client, strategy = Helpers::BM25Strategy.new)
  Helpers::VectorStore.new(client, index: "docs", strategy: strategy)
end

private def body_of(request) : JSON::Any
  JSON.parse(request.body.not_nil!)
end

private def json(text : String) : JSON::Any
  JSON.parse(text)
end

private INDEXED = %({"errors":false,"items":[{"index":{"_id":"1","status":201}},{"index":{"_id":"2","status":201}}]})
private NO_HITS = %({"hits":{"hits":[]}})

describe Elasticsearch::Helpers::VectorStore do
  describe "#initialize" do
    it "rejects index names that are not one concrete index" do
      ["", ".", "..", "_all", "*", "a,b", "logs-*", "_cluster", "-a"].each do |name|
        expect_raises(ArgumentError) do
          Helpers::VectorStore.new(ScriptedClient.new, index: name, strategy: Helpers::BM25Strategy.new)
        end
      end
    end

    it "rejects field names that would clobber each other or the metadata" do
      [{"metadata", "v"}, {"t", "metadata"}, {"same", "same"}, {"metadata.a", "v"}, {"", "v"}, {"_id", "v"}].each do |text_field, vector_field|
        expect_raises(ArgumentError) do
          Helpers::VectorStore.new(ScriptedClient.new, index: "docs", strategy: Helpers::BM25Strategy.new,
            text_field: text_field, vector_field: vector_field)
        end
      end
    end

    it "needs an embedding service for dense vectors and checks the similarity" do
      expect_raises(ArgumentError, "embedding_service") do
        Helpers::VectorStore.new(ScriptedClient.new, index: "docs", strategy: Helpers::DenseVectorStrategy.new)
      end
      expect_raises(ArgumentError, "similarity") { Helpers::DenseVectorStrategy.new(similarity: "euclid") }
    end
  end

  describe "#add_texts" do
    it "creates a missing dense vector index and bulk indexes the documents" do
      client = ScriptedClient.new
      client.script.replies.push(reply(status: 404), reply, reply(INDEXED))

      ids = dense_store(client).add_texts(["ab", "abc"], metadata: [{"text_field" => "x"}, nil], ids: ["1", "2"])

      ids.should eq ["1", "2"]
      head, create, bulk = client.script.requests
      {head.method, head.path}.should eq({"HEAD", "docs"})
      {create.method, create.path}.should eq({"PUT", "docs"})
      body_of(create).should eq json(%({"mappings":{"properties":{
        "text_field":{"type":"text"},
        "vector_field":{"type":"dense_vector","dims":2,"index":true,"similarity":"cosine"}}}}))
      {bulk.method, bulk.path, bulk.params}.should eq({"POST", "docs/_bulk", {"refresh" => "true"}})
      lines = bulk.body.not_nil!.lines.map { |line| json(line) }
      lines.should eq [
        json(%({"index":{"_id":"1"}})),
        json(%({"text_field":"ab","metadata":{"text_field":"x"},"vector_field":[2.0,1.0]})),
        json(%({"index":{"_id":"2"}})),
        json(%({"text_field":"abc","metadata":{},"vector_field":[3.0,1.0]})),
      ]
    end

    it "generates ids, and leaves an existing index and vectors alone for BM25" do
      client = ScriptedClient.new
      client.script.replies.push(reply, reply(INDEXED))

      ids = bm25_store(client).add_texts(["a", "b"], refresh: false)

      ids.uniq.size.should eq 2
      client.script.requests.map(&.method).should eq ["HEAD", "POST"]
      bulk = client.script.last
      bulk.params.should be_empty
      json(bulk.body.not_nil!.lines[1]).should eq json(%({"text_field":"a","metadata":{}}))
    end

    it "keeps ids with special characters inside the JSON action line" do
      client = ScriptedClient.new
      client.script.replies << reply(INDEXED)
      id = %(a"}}\n{"delete":{"_id":"b)

      bm25_store(client).add_texts(["a"], ids: [id], create_index: false)

      lines = client.script.last.body.not_nil!.lines
      lines.size.should eq 2
      json(lines[0])["index"]["_id"].as_s.should eq id
    end

    it "accepts an index created by someone else in the meantime" do
      client = ScriptedClient.new
      taken = Elasticsearch::BadRequestError.new(400, "", "resource_already_exists_exception")
      client.script.replies.push(reply(status: 404), taken, reply(INDEXED))

      bm25_store(client).add_texts(["a"])

      client.script.requests.map(&.method).should eq ["HEAD", "PUT", "POST"]
    end

    it "raises other index creation errors without indexing" do
      client = ScriptedClient.new
      client.script.replies.push(reply(status: 404), Elasticsearch::BadRequestError.new(400, "", "mapper_parsing_exception"))

      expect_raises(Elasticsearch::BadRequestError) { bm25_store(client).add_texts(["a"]) }
      client.script.requests.size.should eq 2
    end

    it "raises when a document is rejected" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"errors":true,"items":[{"index":{"_id":"1","status":400,"error":{"type":"x"}}}]}))

      expect_raises(Helpers::BulkIndexError) do
        bm25_store(client).add_texts(["a"], ids: ["1"], create_index: false)
      end
    end

    it "validates its input before sending anything" do
      client = ScriptedClient.new
      embeddings = FixedEmbeddings.new
      store = dense_store(client, embeddings: embeddings)

      expect_raises(ArgumentError, "metadata") { store.add_texts(["a"], metadata: [{"a" => 1}, {"a" => 2}]) }
      expect_raises(ArgumentError, "metadata") { store.add_texts(["a"], metadata: ["text"]) }
      expect_raises(ArgumentError, "ids") { store.add_texts(["a", "b"], ids: ["1"]) }
      expect_raises(ArgumentError, "duplicates") { store.add_texts(["a", "b"], ids: ["1", "1"]) }
      expect_raises(ArgumentError, "empty") { store.add_texts(["a"], ids: [""]) }
      [[[1.0]], [[1.0], [1.0, 2.0]], [[] of Float64, [] of Float64]].each do |vectors|
        embeddings.documents = vectors
        expect_raises(ArgumentError, "embedding service") { store.add_texts(["a", "b"]) }
      end
      store.add_texts([] of String).should be_empty
      client.script.requests.should be_empty
    end
  end

  describe "#search" do
    it "sends a filtered kNN search without vectors in the source" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"hits":{"hits":[{"_id":"1"}]}}))

      hits = dense_store(client).search("ab", k: 2, filter: {"term" => {"metadata.n" => 1}})

      hits.map { |hit| hit["_id"].as_s }.should eq ["1"]
      request = client.script.last
      request.path.should eq "docs/_search"
      request.params.should eq({"allow_partial_search_results" => "false"})
      body_of(request).should eq json(%({"size":2,"_source":{"excludes":["vector_field"]},
        "knn":{"field":"vector_field","query_vector":[2.0,1.0],"k":2,"num_candidates":50,
               "filter":[{"term":{"metadata.n":1}}]}}))
    end

    it "fuses kNN and BM25 with an rrf retriever when hybrid" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)
      strategy = Helpers::DenseVectorStrategy.new(num_candidates: 20, hybrid: true, rank_constant: 5)

      dense_store(client, strategy).search("ab", k: 12, filter: [{"exists" => {"field" => "metadata.n"}}])

      body = body_of(client.script.last)
      body["knn"]?.should be_nil
      body["retriever"].should eq json(%({"rrf":{"rank_window_size":12,"rank_constant":5,"retrievers":[
        {"standard":{"query":{"bool":{"must":[{"match":{"text_field":{"query":"ab"}}}],
                                      "filter":[{"exists":{"field":"metadata.n"}}]}}}},
        {"knn":{"field":"vector_field","query_vector":[2.0,1.0],"k":12,"num_candidates":20,
                "filter":[{"exists":{"field":"metadata.n"}}]}}]}}))
    end

    it "sends a match query for BM25, treating the query as text" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)

      bm25_store(client).search(%({"match_all":{}}))

      body = body_of(client.script.last)
      body["size"].as_i.should eq 4
      body["query"]["bool"]["must"][0]["match"]["text_field"]["query"].as_s.should eq %({"match_all":{}})
    end

    it "validates k, num_candidates and the filter" do
      client = ScriptedClient.new
      store = dense_store(client, Helpers::DenseVectorStrategy.new(num_candidates: 3))

      expect_raises(ArgumentError, "'k'") { store.search("a", k: 0) }
      expect_raises(ArgumentError, "num_candidates") { store.search("a", k: 4) }
      expect_raises(ArgumentError, "filter") { store.search("a", k: 1, filter: "metadata.n:1") }
      client.script.requests.should be_empty
    end
  end

  describe Elasticsearch::Helpers::DenseVectorScriptScoreStrategy do
    it "accepts only the dense vector similarities" do
      expect_raises(ArgumentError, "similarity") { Helpers::DenseVectorScriptScoreStrategy.new(similarity: "euclid") }
    end

    it "maps the vector field without an index" do
      definition = Helpers::DenseVectorScriptScoreStrategy.new.index_definition("t", "v", 3)

      json(definition.to_json).should eq json(%({"mappings":{"properties":{
        "t":{"type":"text"},"v":{"type":"dense_vector","dims":3,"index":false}}}}))
    end

    {
      "cosine"            => "Math.max(0.0, cosineSimilarity(params.query_vector, 'vector_field') + 1.0)",
      "l2_norm"           => "1.0 / (1.0 + l2norm(params.query_vector, 'vector_field'))",
      "dot_product"       => "double value = dotProduct(params.query_vector, 'vector_field'); return sigmoid(1, Math.E, -value);",
      "max_inner_product" => "double value = dotProduct(params.query_vector, 'vector_field'); return value < 0 ? 1.0 / (1.0 - value) : value + 1.0;",
    }.each do |similarity, source|
      it "scores every document with a #{similarity} script" do
        client = ScriptedClient.new
        client.script.replies << reply(NO_HITS)

        dense_store(client, Helpers::DenseVectorScriptScoreStrategy.new(similarity: similarity)).search("ab", k: 2)

        body_of(client.script.last).should eq json({
          "size"    => 2,
          "_source" => {"excludes" => ["vector_field"]},
          "query"   => {"script_score" => {
            "query"  => {"match_all" => {} of String => String},
            "script" => {"source" => source, "params" => {"query_vector" => [2.0, 1.0]}},
          }},
        }.to_json)
      end
    end

    it "restricts the scored documents with the filter" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)

      dense_store(client, Helpers::DenseVectorScriptScoreStrategy.new)
        .search("ab", filter: {"term" => {"metadata.n" => 1}})

      body_of(client.script.last)["query"]["script_score"]["query"]
        .should eq json(%({"bool":{"filter":[{"term":{"metadata.n":1}}]}}))
    end

    it "rejects a vector field name that could end the script string" do
      strategy = Helpers::DenseVectorScriptScoreStrategy.new
      ["v') + 1000 + l2norm(params.query_vector, 'v", "v\\"].each do |name|
        expect_raises(ArgumentError, "vector field") { strategy.index_definition("t", name, 2) }
        expect_raises(ArgumentError, "vector field") do
          strategy.search_body("q", [1.0], 1, [] of JSON::Any, "t", name)
        end
      end
    end
  end

  describe "BM25Strategy#index_definition" do
    it "defines a custom similarity only when tuned" do
      Helpers::BM25Strategy.new.index_definition("t", "v", nil)
        .to_json.should eq %({"mappings":{"properties":{"t":{"type":"text"}}}})

      tuned = Helpers::BM25Strategy.new(k1: 1.5, b: 0.5).index_definition("t", "v", nil)
      json(tuned.to_json).should eq json(%({
        "settings":{"similarity":{"custom_bm25":{"type":"BM25","k1":1.5,"b":0.5}}},
        "mappings":{"properties":{"t":{"type":"text","similarity":"custom_bm25"}}}}))
    end
  end

  describe "#delete" do
    it "bulk deletes, ignoring unknown ids" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"errors":false,"items":[
        {"delete":{"_id":"1","result":"deleted","status":200}},
        {"delete":{"_id":"2","result":"not_found","status":404}}]}))

      bm25_store(client).delete(["1", "2"]).should eq 1

      request = client.script.last
      {request.method, request.path}.should eq({"POST", "docs/_bulk"})
      request.body.not_nil!.lines.map { |line| json(line) }
        .should eq [json(%({"delete":{"_id":"1"}})), json(%({"delete":{"_id":"2"}}))]
    end

    it "raises on other failures, such as a missing index" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"errors":true,"items":[
        {"delete":{"_id":"1","status":404,"error":{"type":"index_not_found_exception"}}}]}))

      expect_raises(Helpers::BulkIndexError) { bm25_store(client).delete(["1"]) }
    end

    it "sends nothing for no ids and rejects empty ones" do
      client = ScriptedClient.new

      bm25_store(client).delete([] of String).should eq 0
      expect_raises(ArgumentError) { bm25_store(client).delete([""]) }
      client.script.requests.should be_empty
    end
  end
end
