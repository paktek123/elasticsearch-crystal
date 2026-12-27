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

# The body a store with these options sends to create its index.
private def created_body(strategy, **options) : JSON::Any
  client = ScriptedClient.new
  client.script.replies.push(reply(status: 404), reply, reply(INDEXED))
  Helpers::VectorStore.new(client, **options, index: "docs", strategy: strategy).add_texts(["a"])
  body_of(client.script.requests[1])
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

    it "needs an embedding service only when a call has no vector, and checks the similarity" do
      client = ScriptedClient.new
      store = Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::DenseVectorStrategy.new)
      expect_raises(ArgumentError, "embedding_service") { store.add_texts(["a"]) }
      expect_raises(ArgumentError, "embedding_service") { store.search("a") }
      expect_raises(ArgumentError, "embedding_service") { store.max_marginal_relevance_search("a") }
      client.script.requests.should be_empty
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

  describe "metadata_mappings and index_settings" do
    mappings = {"kind" => {"type" => "keyword"}}
    settings = {"index" => {"number_of_shards" => 2}, "similarity" => {"other" => {"type" => "boolean"}}}

    it "adds metadata mappings under the metadata field" do
      create = created_body(Helpers::BM25Strategy.new, metadata_mappings: mappings)

      create.should eq json(%({"mappings":{"properties":{"text_field":{"type":"text"},
        "metadata":{"properties":{"kind":{"type":"keyword"}}}}}}))
    end

    it "adds index settings" do
      create = created_body(Helpers::BM25Strategy.new, index_settings: {"number_of_shards" => 2})

      create.should eq json(%({"settings":{"number_of_shards":2},
        "mappings":{"properties":{"text_field":{"type":"text"}}}}))
    end

    it "merges both with the settings of a tuned BM25 strategy" do
      create = created_body(Helpers::BM25Strategy.new(k1: 1.5, b: 0.5),
        metadata_mappings: mappings, index_settings: settings)

      create["settings"].should eq json(%({"similarity.custom_bm25.type":"BM25","similarity.custom_bm25.k1":1.5,
        "similarity.custom_bm25.b":0.5,"number_of_shards":2,"similarity.other.type":"boolean"}))
      create["mappings"]["properties"]["text_field"]["similarity"].should eq "custom_bm25"
      create["mappings"]["properties"]["metadata"]["properties"]["kind"]["type"].should eq "keyword"
    end

    it "rejects a setting the strategy sets, however it is spelled" do
      strategy = Helpers::SparseVectorStrategy.new
      [{"default_pipeline" => "x"}, {"index.default_pipeline" => "x"}, {"index" => {"default_pipeline" => "x"}}].each do |conflict|
        client = ScriptedClient.new
        client.script.replies << reply(status: 404)
        store = Helpers::VectorStore.new(client, index: "docs", strategy: strategy, index_settings: conflict)

        expect_raises(ArgumentError, "'default_pipeline'") { store.add_texts(["a"]) }
        # Nothing was set up: only the existence check was sent.
        client.script.requests.map(&.method).should eq ["HEAD"]
      end
    end

    it "rejects values that are not JSON objects before any request" do
      client = ScriptedClient.new
      {["a"], "a", 1}.each do |value|
        expect_raises(ArgumentError, "metadata_mappings") do
          Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::BM25Strategy.new, metadata_mappings: value)
        end
        expect_raises(ArgumentError, "index_settings") do
          Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::BM25Strategy.new, index_settings: value)
        end
      end
      expect_raises(ArgumentError, "metadata_mappings") do
        Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::BM25Strategy.new,
          metadata_mappings: {"kind" => "keyword"})
      end
      client.script.requests.should be_empty
    end

    it "leaves the create body unchanged without them" do
      created_body(Helpers::BM25Strategy.new).should eq json(%({"mappings":{"properties":{"text_field":{"type":"text"}}}}))
    end
  end

  describe "precomputed vectors" do
    it "indexes the given vectors without an embedding service" do
      client = ScriptedClient.new
      client.script.replies.push(reply(status: 404), reply, reply(INDEXED))
      store = Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::DenseVectorStrategy.new)

      store.add_texts(["a", "b"], ids: ["1", "2"], vectors: [[1.0, 0.0, 0.0], [0.0, 1.0, 0.0]])

      _, create, bulk = client.script.requests
      body_of(create)["mappings"]["properties"]["vector_field"]["dims"].should eq 3
      json(bulk.body.not_nil!.lines[3])["vector_field"].should eq json("[0.0,1.0,0.0]")
    end

    it "searches with a vector, with or without the text" do
      client = ScriptedClient.new
      client.script.replies.push(reply(NO_HITS), reply(NO_HITS))
      store = Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::DenseVectorStrategy.new)

      store.search(query_vector: [0.5, 0.5])
      store.search("ignored", query_vector: [0.5, 0.5])

      client.script.requests.each do |request|
        body_of(request)["knn"]["query_vector"].should eq json("[0.5,0.5]")
      end
    end

    it "needs the text as well for hybrid search" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)
      store = dense_store(client, Helpers::DenseVectorStrategy.new(hybrid: true))

      expect_raises(ArgumentError, "query text") { store.search(query_vector: [1.0]) }
      client.script.requests.should be_empty

      store.search("fox", query_vector: [1.0])
      body = body_of(client.script.last)
      body["retriever"]["rrf"]["retrievers"][1]["knn"]["query_vector"].should eq json("[1.0]")
    end

    it "rejects bad or unusable vectors before any request" do
      client = ScriptedClient.new
      store = dense_store(client)
      [[[1.0]], [[1.0], [1.0, 2.0]], [[] of Float64, [] of Float64]].each do |vectors|
        expect_raises(ArgumentError, "'vectors'") { store.add_texts(["a", "b"], vectors: vectors) }
      end
      expect_raises(ArgumentError, "empty") { store.search(query_vector: [] of Float64) }
      expect_raises(ArgumentError, "query text or") { store.search }

      text_only = bm25_store(client)
      expect_raises(ArgumentError, "no vectors") { text_only.add_texts(["a"], vectors: [[1.0]]) }
      expect_raises(ArgumentError, "no vectors") { text_only.search("a", query_vector: [1.0]) }
      expect_raises(ArgumentError, "query text") { text_only.search }
      client.script.requests.should be_empty
    end
  end

  describe "Elasticsearch::Helpers.maximal_marginal_relevance" do
    query = [1.0, 0.0]
    # A close match, a near-duplicate of it and a less similar but different vector.
    vectors = [[0.9, -0.45], [0.9, 0.44], [0.9, 0.45]]

    it "keeps similarity order when lambda_mult is 1" do
      Helpers.maximal_marginal_relevance(query, vectors, 3, 1).should eq [1, 0, 2]
    end

    it "skips a near-duplicate when lambda_mult is low" do
      Helpers.maximal_marginal_relevance(query, vectors, 2, 0.3).should eq [1, 0]
      Helpers.maximal_marginal_relevance(query, vectors, 2, 1.0).should eq [1, 0]
      duplicates = [[0.9, 0.44], [0.9, 0.45], [0.5, -0.87]]
      Helpers.maximal_marginal_relevance(query, duplicates, 2, 1.0).should eq [0, 1]
      Helpers.maximal_marginal_relevance(query, duplicates, 2, 0.3).should eq [0, 2]
    end

    it "handles zero vectors, fewer vectors than k and nothing to pick" do
      Helpers.maximal_marginal_relevance(query, [[0.0, 0.0], [1.0, 0.0]], 5).should eq [1, 0]
      Helpers.maximal_marginal_relevance([0.0, 0.0], vectors, 2).size.should eq 2
      Helpers.maximal_marginal_relevance(query, [] of Array(Float64), 4).should be_empty
      Helpers.maximal_marginal_relevance(query, vectors, 0).should be_empty
    end

    it "rejects a lambda_mult outside 0..1 and unequal lengths" do
      [-0.1, 1.1, Float64::NAN].each do |lambda_mult|
        expect_raises(ArgumentError, "lambda_mult") { Helpers.maximal_marginal_relevance(query, vectors, 1, lambda_mult) }
      end
      expect_raises(ArgumentError, "as long") { Helpers.maximal_marginal_relevance(query, [[1.0]], 1) }
    end
  end

  describe "#max_marginal_relevance_search" do
    it "fetches the candidates with their vectors and returns hits without them" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"hits":{"hits":[
        {"_id":"1","fields":{"vector_field":[0.9,0.44]}},
        {"_id":"2","fields":{"vector_field":[0.9,0.45]}},
        {"_id":"3","fields":{"vector_field":[0.5,-0.87],"other":[1]}}]}}))
      store = dense_store(client)

      hits = store.max_marginal_relevance_search(query_vector: [1.0, 0.0], k: 2, num_candidates: 3, lambda_mult: 0.3)

      hits.should eq [json(%({"_id":"1"})), json(%({"_id":"3","fields":{"other":[1]}}))]
      body = body_of(client.script.last)
      body["size"].should eq 3
      body["knn"]["k"].should eq 3
      body["fields"].should eq json(%(["vector_field"]))
      body["_source"].should eq json(%({"excludes":["vector_field"]}))
    end

    it "embeds the query and returns nothing for no hits" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)

      dense_store(client).max_marginal_relevance_search("ab").should be_empty

      body_of(client.script.last)["knn"]["query_vector"].should eq json("[2.0,1.0]")
      body_of(client.script.last)["size"].should eq 20
    end

    it "raises when a hit has no vector" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"hits":{"hits":[{"_id":"1"}]}}))

      expect_raises(Elasticsearch::Error, "has no 'vector_field' vector") do
        dense_store(client).max_marginal_relevance_search("ab")
      end
    end

    it "validates its arguments before any request" do
      client = ScriptedClient.new
      store = dense_store(client)

      expect_raises(ArgumentError, "'k'") { store.max_marginal_relevance_search("a", k: 0) }
      expect_raises(ArgumentError, "num_candidates") { store.max_marginal_relevance_search("a", k: 5, num_candidates: 4) }
      expect_raises(ArgumentError, "lambda_mult") { store.max_marginal_relevance_search("a", lambda_mult: 2) }
      expect_raises(ArgumentError, "stores vectors") { bm25_store(client).max_marginal_relevance_search("a") }
      client.script.requests.should be_empty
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

  describe "#delete with a filter" do
    deleted = %({"timed_out":false,"total":3,"deleted":3,"failures":[]})

    it "deletes by query with one clause, refreshing the index" do
      client = ScriptedClient.new
      client.script.replies.push(reply(deleted))

      bm25_store(client).delete(filter: {"term" => {"metadata.source.keyword" => "a.pdf"}}).should eq 3
      request = client.script.requests.first
      {request.method, request.path, request.params}.should eq({"POST", "docs/_delete_by_query", {"refresh" => "true"}})
      body_of(request).should eq json(%({"query":{"bool":{"filter":[{"term":{"metadata.source.keyword":"a.pdf"}}]}}}))
    end

    it "requires all clauses of an array and can skip the refresh" do
      client = ScriptedClient.new
      client.script.replies.push(reply(deleted))
      clauses = [{"term" => {"metadata.n" => 1}}, {"exists" => {"field" => "metadata.m"}}]

      bm25_store(client).delete(filter: clauses, refresh: false)
      request = client.script.requests.first
      request.params.has_key?("refresh").should be_false
      body_of(request)["query"]["bool"]["filter"].should eq JSON.parse(clauses.to_json)
    end

    it "rejects a missing or empty filter without a request" do
      client = ScriptedClient.new
      store = bm25_store(client)

      [nil, {} of String => String, [] of String, [{} of String => String], "a.pdf"].each do |filter|
        expect_raises(ArgumentError, "filter") { store.delete(filter: filter) }
      end
      client.script.requests.should be_empty
    end

    it "raises on failures or a timeout in the response" do
      {
        %({"timed_out":false,"deleted":1,"failures":[{"id":"2","status":429}]}) => "1 failures",
        %({"timed_out":true,"deleted":1,"failures":[]})                         => "timed out",
      }.each do |response, message|
        client = ScriptedClient.new
        client.script.replies.push(reply(response))

        expect_raises(Elasticsearch::Error, message) do
          bm25_store(client).delete(filter: {"term" => {"metadata.n" => 1}})
        end
      end
    end
  end

  describe Elasticsearch::Helpers::SparseVectorStrategy do
    it "checks the model, creates the pipeline and then the index" do
      client = ScriptedClient.new
      client.script.replies.push(reply(status: 404), reply, reply, reply, reply(INDEXED))
      store = Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::SparseVectorStrategy.new)

      store.add_texts(["a", "b"], ids: ["1", "2"])

      _, check, pipeline, create, bulk = client.script.requests
      {check.method, check.path}.should eq({"POST", "_ml/trained_models/.elser_model_2/_infer"})
      body_of(check).should eq json(%({"docs":[{"text_field":"deployment check"}]}))
      name = ".elser_model_2_text_field_vector_field_sparse_embedding"
      {pipeline.method, pipeline.path}.should eq({"PUT", "_ingest/pipeline/#{name}"})
      body_of(pipeline)["processors"].should eq json(%([{"inference":{"model_id":".elser_model_2",
        "input_output":[{"input_field":"text_field","output_field":"vector_field.tokens"}]}}]))
      {create.method, create.path}.should eq({"PUT", "docs"})
      body_of(create).should eq json(%({"settings":{"default_pipeline":"#{name}"},"mappings":{"properties":{
        "text_field":{"type":"text"},
        "vector_field":{"properties":{"tokens":{"type":"sparse_vector"}}}}}}))
      json(bulk.body.not_nil!.lines[1]).should eq json(%({"text_field":"a","metadata":{}}))
    end

    it "raises a clear error, creating nothing, when the model is not deployed" do
      [Elasticsearch::NotFoundError.new(404), Elasticsearch::ConflictError.new(409)].each do |error|
        client = ScriptedClient.new
        client.script.replies.push(reply(status: 404), error)
        store = Helpers::VectorStore.new(client, index: "docs",
          strategy: Helpers::SparseVectorStrategy.new(model_id: "my-model"))

        expect_raises(Elasticsearch::Error, "Model 'my-model' is not deployed") { store.add_texts(["a"]) }
        client.script.requests.map(&.method).should eq ["HEAD", "POST"]
      end
    end

    it "accepts a deployed model that expects another input field" do
      client = ScriptedClient.new
      client.script.replies.push(Elasticsearch::BadRequestError.new(400), reply)

      Helpers::SparseVectorStrategy.new.before_index_creation(client, "t", "v")

      client.script.requests.map(&.method).should eq ["POST", "PUT"]
    end

    it "searches with a filtered sparse_vector query and no embedding service" do
      client = ScriptedClient.new
      client.script.replies << reply(NO_HITS)
      store = Helpers::VectorStore.new(client, index: "docs", strategy: Helpers::SparseVectorStrategy.new)

      store.search("fox", k: 2, filter: {"term" => {"metadata.kind" => "animal"}})

      body = body_of(client.script.last)
      body["query"].should eq json(%({"bool":{
        "must":[{"sparse_vector":{"field":"vector_field.tokens","inference_id":".elser_model_2","query":"fox"}}],
        "filter":[{"term":{"metadata.kind":"animal"}}]}}))
      body["size"].should eq 2
    end
  end

  describe Elasticsearch::Helpers::ElasticsearchEmbeddings do
    it "embeds all texts in one request and keeps their order" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"inference_results":[{"predicted_value":[1,0.5]},{"predicted_value":[2.5,3.0]}]}))
      embeddings = Helpers::ElasticsearchEmbeddings.new(client, model_id: "e5", input_field: "content")

      embeddings.embed_documents(["a", "b"]).should eq [[1.0, 0.5], [2.5, 3.0]]

      request = client.script.requests.first
      client.script.requests.size.should eq 1
      {request.method, request.path}.should eq({"POST", "_ml/trained_models/e5/_infer"})
      body_of(request).should eq json(%({"docs":[{"content":"a"},{"content":"b"}]}))
    end

    it "embeds a query, and sends nothing for no texts" do
      client = ScriptedClient.new
      client.script.replies << reply(%({"inference_results":[{"predicted_value":[0.25]}]}))
      embeddings = Helpers::ElasticsearchEmbeddings.new(client, model_id: "e5")

      embeddings.embed_documents([] of String).should be_empty
      embeddings.embed_query("a").should eq [0.25]
      body_of(client.script.last).should eq json(%({"docs":[{"text_field":"a"}]}))
    end

    it "raises when a result has no vector or one is missing" do
      client = ScriptedClient.new
      client.script.replies.push(reply(%({"inference_results":[{"error":"bad input"}]})),
        reply(%({"inference_results":[]})))
      embeddings = Helpers::ElasticsearchEmbeddings.new(client, model_id: "e5")

      expect_raises(Elasticsearch::Error, "bad input") { embeddings.embed_query("a") }
      expect_raises(Elasticsearch::Error, "0 results for 1 texts") { embeddings.embed_query("a") }
    end
  end
end
