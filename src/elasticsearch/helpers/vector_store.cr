require "json"
require "uuid"

require "../api/namespace/common"
require "../api/utils"
require "./bulk"

module Elasticsearch
  module Helpers
    # Turns text into vectors, for `VectorStore` strategies that need them.
    #
    # ```
    # class MyEmbeddings
    #   include Elasticsearch::Helpers::EmbeddingService
    #
    #   def embed_documents(texts : Array(String)) : Array(Array(Float64))
    #     texts.map { |text| embed_query(text) }
    #   end
    #
    #   def embed_query(text : String) : Array(Float64)
    #     # call your model here
    #   end
    # end
    # ```
    module EmbeddingService
      # One vector per text, in the same order.
      abstract def embed_documents(texts : Array(String)) : Array(Array(Float64))

      abstract def embed_query(text : String) : Array(Float64)
    end

    # Embeds texts with a text embedding model deployed in the cluster, using
    # `ml.infer_trained_model`. Needs a license that includes machine learning.
    class ElasticsearchEmbeddings
      include EmbeddingService

      # `input_field` is the input field name the model expects.
      def initialize(@client : Elasticsearch::API::Client, *, @model_id : String,
                     @input_field : String = "text_field")
      end

      # Sends all texts in one request and returns their vectors in the same order.
      def embed_documents(texts : Array(String)) : Array(Array(Float64))
        return [] of Array(Float64) if texts.empty?
        docs = texts.map { |text| {@input_field => text} }
        response = @client.ml.infer_trained_model({:model_id => @model_id, :body => {"docs" => docs}})
        results = response.as(JSON::Any)["inference_results"].as_a
        unless results.size == texts.size
          raise Elasticsearch::Error.new("Model '#{@model_id}' returned #{results.size} results for #{texts.size} texts")
        end
        results.map do |result|
          unless vector = result["predicted_value"]?.try(&.as_a?)
            detail = result["error"]? || result["warning"]? || "no 'predicted_value' vector"
            raise Elasticsearch::Error.new("Model '#{@model_id}' did not return an embedding: #{detail}")
          end
          vector.map { |value| value.as_i64?.try(&.to_f) || value.as_f }
        end
      end

      def embed_query(text : String) : Array(Float64)
        embed_documents([text]).first
      end
    end

    # Picks up to `k` of `vectors` by maximal marginal relevance and returns their positions,
    # in the order picked. Each step takes the vector with the highest
    # `lambda_mult * similarity to the query - (1 - lambda_mult) * similarity to the closest
    # one already picked`, by cosine similarity; the first is the one closest to the query.
    # `lambda_mult` 1 ranks by relevance alone, 0 by diversity. A zero vector has
    # similarity 0 to everything.
    def self.maximal_marginal_relevance(query_vector : Array(Float64), vectors : Array(Array(Float64)),
                                        k : Int32, lambda_mult : Number = 0.5) : Array(Int32)
      raise ArgumentError.new("Argument 'k' must not be negative") if k < 0
      unless 0 <= lambda_mult <= 1
        raise ArgumentError.new("Argument 'lambda_mult' must be between 0 and 1")
      end
      unless vectors.all? { |v| v.size == query_vector.size }
        raise ArgumentError.new("All vectors must be as long as the query vector")
      end

      relevance = vectors.map { |v| cosine_similarity(query_vector, v) }
      # Similarity of each vector to the closest one picked so far.
      redundancy = Array(Float64).new(vectors.size, -1.0)
      remaining = (0...vectors.size).to_a
      picked = [] of Int32
      while picked.size < k && !remaining.empty?
        best = remaining.max_by do |i|
          picked.empty? ? relevance[i] : lambda_mult * relevance[i] - (1 - lambda_mult) * redundancy[i]
        end
        picked << best
        remaining.delete(best)
        remaining.each { |i| redundancy[i] = Math.max(redundancy[i], cosine_similarity(vectors[i], vectors[best])) }
      end
      picked
    end

    private def self.cosine_similarity(a : Array(Float64), b : Array(Float64)) : Float64
      dot = norm_a = norm_b = 0.0
      a.each_with_index do |value, i|
        dot += value * b[i]
        norm_a += value * value
        norm_b += b[i] * b[i]
      end
      return 0.0 if norm_a == 0 || norm_b == 0
      dot / (Math.sqrt(norm_a) * Math.sqrt(norm_b))
    end

    # How a `VectorStore` maps its index and queries it.
    abstract class VectorStrategy
      # Whether the store must embed texts and queries for this strategy.
      abstract def needs_embeddings? : Bool

      # Whether a search needs the query text even when the caller supplies the query
      # vector. Only asked of strategies that need embeddings.
      def needs_query_text? : Bool
        false
      end

      # The body used to create the index. `dimensions` is the length of the vectors,
      # nil when the strategy needs none.
      abstract def index_definition(text_field : String, vector_field : String, dimensions : Int32?)

      # The search body for the `k` best hits. `filter` is a list of query clauses.
      # `query_vector` is nil when the strategy needs no embeddings.
      abstract def search_body(query : String, query_vector : Array(Float64)?, k : Int32,
                               filter : Array(JSON::Any), text_field : String,
                               vector_field : String) : Hash(String, JSON::Any)

      # Called before the store creates its index, to set up what the index needs.
      # Does nothing by default.
      def before_index_creation(client : Elasticsearch::API::Client, text_field : String,
                                vector_field : String) : Nil
      end

      private def json(value) : JSON::Any
        JSON.parse(value.to_json)
      end

      private def match_query(query : String, filter : Array(JSON::Any), text_field : String)
        {"bool" => {"must" => [{"match" => {text_field => {"query" => query}}}], "filter" => filter}}
      end
    end

    # Approximate kNN search on a `dense_vector` field.
    #
    # With `hybrid: true` the kNN hits are fused with a BM25 match on the text using the
    # `rrf` retriever (Elasticsearch 8.16+). RRF needs a paid or trial license: on a
    # basic license the search raises `Elasticsearch::ApiError`.
    class DenseVectorStrategy < VectorStrategy
      SIMILARITIES = {"cosine", "dot_product", "l2_norm", "max_inner_product"}

      # `num_candidates` defaults to ten times `k`, between 50 and 10000. The `rank_*`
      # options apply to hybrid search; the window defaults to `k`, at least 10.
      def initialize(@similarity : String = "cosine", @num_candidates : Int32? = nil,
                     @hybrid : Bool = false, @rank_constant : Int32? = nil,
                     @rank_window_size : Int32? = nil)
        unless SIMILARITIES.includes?(@similarity)
          raise ArgumentError.new("Argument 'similarity' must be one of #{SIMILARITIES.join(", ")}")
        end
      end

      def needs_embeddings? : Bool
        true
      end

      # Hybrid search matches the text too.
      def needs_query_text? : Bool
        @hybrid
      end

      def index_definition(text_field : String, vector_field : String, dimensions : Int32?)
        raise ArgumentError.new("A dense vector index needs the vector dimensions") unless dimensions
        {
          "mappings" => {"properties" => {
            text_field   => json({"type" => "text"}),
            vector_field => json({"type" => "dense_vector", "dims" => dimensions,
                                  "index" => true, "similarity" => @similarity}),
          }},
        }
      end

      def search_body(query : String, query_vector : Array(Float64)?, k : Int32,
                      filter : Array(JSON::Any), text_field : String,
                      vector_field : String) : Hash(String, JSON::Any)
        raise ArgumentError.new("Dense vector search needs a query vector") unless query_vector
        candidates = @num_candidates || (k * 10).clamp(50, 10_000)
        if candidates < k
          raise ArgumentError.new("Argument 'num_candidates' must not be smaller than 'k'")
        end
        knn = {
          "field"          => json(vector_field),
          "query_vector"   => json(query_vector),
          "k"              => json(k),
          "num_candidates" => json(candidates),
          "filter"         => json(filter),
        }
        return {"knn" => json(knn)} unless @hybrid

        rrf = {
          "retrievers" => json([
            json({"standard" => {"query" => match_query(query, filter, text_field)}}),
            json({"knn" => knn}),
          ]),
          "rank_window_size" => json(@rank_window_size || {k, 10}.max),
        }
        if constant = @rank_constant
          rrf["rank_constant"] = json(constant)
        end
        {"retriever" => json({"rrf" => rrf})}
      end
    end

    # Exact (brute force) nearest neighbour search: a `script_score` query scores every
    # document that passes the filter, on a `dense_vector` field that is not indexed.
    # Recall is complete, but the cost grows with the number of documents scored, so it
    # suits small or heavily filtered data sets.
    class DenseVectorScriptScoreStrategy < VectorStrategy
      def initialize(@similarity : String = "cosine")
        unless DenseVectorStrategy::SIMILARITIES.includes?(@similarity)
          raise ArgumentError.new("Argument 'similarity' must be one of #{DenseVectorStrategy::SIMILARITIES.join(", ")}")
        end
      end

      def needs_embeddings? : Bool
        true
      end

      def index_definition(text_field : String, vector_field : String, dimensions : Int32?)
        raise ArgumentError.new("A dense vector index needs the vector dimensions") unless dimensions
        check_vector_field(vector_field)
        {
          "mappings" => {"properties" => {
            text_field   => json({"type" => "text"}),
            vector_field => json({"type" => "dense_vector", "dims" => dimensions, "index" => false}),
          }},
        }
      end

      def search_body(query : String, query_vector : Array(Float64)?, k : Int32,
                      filter : Array(JSON::Any), text_field : String,
                      vector_field : String) : Hash(String, JSON::Any)
        raise ArgumentError.new("Dense vector search needs a query vector") unless query_vector
        check_vector_field(vector_field)
        scored = filter.empty? ? json({"match_all" => {} of String => String}) : json({"bool" => {"filter" => filter}})
        script = {"source" => json(script_source(vector_field)), "params" => json({"query_vector" => query_vector})}
        {"query" => json({"script_score" => {"query" => scored, "script" => script}})}
      end

      # The field name is written into the script, inside a single-quoted string.
      private def check_vector_field(name : String) : Nil
        if name.includes?('\'') || name.includes?('\\')
          raise ArgumentError.new("The vector field name must not contain quotes or backslashes")
        end
      end

      # Elasticsearch rejects negative scores, so every similarity is shifted or mapped
      # to a non-negative value that still grows as vectors get closer.
      private def script_source(field : String) : String
        case @similarity
        when "cosine"
          # Rounding can put the cosine of opposite vectors just below -1.
          "Math.max(0.0, cosineSimilarity(params.query_vector, '#{field}') + 1.0)"
        when "l2_norm"
          "1.0 / (1.0 + l2norm(params.query_vector, '#{field}'))"
        when "dot_product"
          "double value = dotProduct(params.query_vector, '#{field}'); return sigmoid(1, Math.E, -value);"
        else # max_inner_product
          "double value = dotProduct(params.query_vector, '#{field}'); " \
          "return value < 0 ? 1.0 / (1.0 - value) : value + 1.0;"
        end
      end
    end

    # Full-text BM25 search; needs no embedding service.
    class BM25Strategy < VectorStrategy
      SIMILARITY = "custom_bm25"

      # Passing `k1` or `b` defines a custom similarity on the index. Leave both nil to
      # use the default BM25 (needed where custom similarities are not allowed).
      def initialize(@k1 : Float64? = nil, @b : Float64? = nil)
      end

      def needs_embeddings? : Bool
        false
      end

      def index_definition(text_field : String, vector_field : String, dimensions : Int32?)
        field = {"type" => "text"}
        definition = {} of String => JSON::Any
        if @k1 || @b
          field["similarity"] = SIMILARITY
          parameters = {"type" => json("BM25")}
          @k1.try { |v| parameters["k1"] = json(v) }
          @b.try { |v| parameters["b"] = json(v) }
          definition["settings"] = json({"similarity" => {SIMILARITY => parameters}})
        end
        definition["mappings"] = json({"properties" => {text_field => field}})
        definition
      end

      def search_body(query : String, query_vector : Array(Float64)?, k : Int32,
                      filter : Array(JSON::Any), text_field : String,
                      vector_field : String) : Hash(String, JSON::Any)
        {"query" => json(match_query(query, filter, text_field))}
      end
    end

    # Sparse retrieval with a model, by default ELSER, that runs in the cluster: an ingest
    # pipeline embeds each document and a `sparse_vector` query (Elasticsearch 8.15+)
    # embeds the search text, so no embedding service is needed.
    #
    # The model must already be deployed under `model_id`, which needs a license that
    # includes machine learning.
    class SparseVectorStrategy < VectorStrategy
      TOKENS_FIELD = "tokens"

      getter model_id : String

      def initialize(@model_id : String = ".elser_model_2")
        raise ArgumentError.new("Argument 'model_id' must not be empty") if @model_id.blank?
      end

      def needs_embeddings? : Bool
        false
      end

      # The field names are part of the name, so that stores with different fields do
      # not overwrite each other's pipeline.
      def pipeline_name(text_field : String, vector_field : String) : String
        "#{@model_id}_#{text_field}_#{vector_field}_sparse_embedding"
      end

      # Checks the deployment, then creates (or replaces) the ingest pipeline.
      def before_index_creation(client : Elasticsearch::API::Client, text_field : String,
                                vector_field : String) : Nil
        check_deployed(client)
        processor = {"inference" => {
          "model_id"     => @model_id,
          "input_output" => [{"input_field" => text_field, "output_field" => "#{vector_field}.#{TOKENS_FIELD}"}],
        }}
        client.ingest.put_pipeline({:id   => pipeline_name(text_field, vector_field),
                                    :body => {"description" => "Sparse embeddings for VectorStore",
                                              "processors" => [processor]}})
      end

      def index_definition(text_field : String, vector_field : String, dimensions : Int32?)
        {
          "settings" => {"default_pipeline" => pipeline_name(text_field, vector_field)},
          "mappings" => {"properties" => {
            text_field   => json({"type" => "text"}),
            vector_field => json({"properties" => {TOKENS_FIELD => {"type" => "sparse_vector"}}}),
          }},
        }
      end

      def search_body(query : String, query_vector : Array(Float64)?, k : Int32,
                      filter : Array(JSON::Any), text_field : String,
                      vector_field : String) : Hash(String, JSON::Any)
        sparse = {"field" => "#{vector_field}.#{TOKENS_FIELD}", "inference_id" => @model_id, "query" => query}
        {"query" => json({"bool" => {"must" => [{"sparse_vector" => sparse}], "filter" => filter}})}
      end

      # Runs one inference: Elasticsearch answers 404 for a model it does not have and
      # 409 for one that is not deployed.
      private def check_deployed(client : Elasticsearch::API::Client) : Nil
        client.ml.infer_trained_model({:model_id => @model_id,
                                       :body     => {"docs" => [{"text_field" => "deployment check"}]}})
      rescue ex : Elasticsearch::NotFoundError | Elasticsearch::ConflictError
        raise Elasticsearch::Error.new("Model '#{@model_id}' is not deployed. Download it and start " \
                                       "its deployment before using SparseVectorStrategy (#{ex.message})")
      rescue Elasticsearch::BadRequestError
        # Deployed, but it expects another input field name.
      end
    end

    # Stores texts with their metadata in one index and searches them with a `VectorStrategy`.
    #
    # Each document holds the text in `text_field`, the vector (if the strategy uses one) in
    # `vector_field` and the metadata object under `metadata`, so filters address
    # `metadata.<key>`.
    #
    # ```
    # store = Elasticsearch::Helpers::VectorStore.new(client, index: "docs",
    #   strategy: Elasticsearch::Helpers::DenseVectorStrategy.new, embedding_service: MyEmbeddings.new)
    # store.add_texts(["a red fox"], metadata: [{"kind" => "animal"}], ids: ["1"])
    # store.search("fox", k: 3, filter: {"term" => {"metadata.kind.keyword" => "animal"}})
    # store.delete(["1"])
    # ```
    #
    # `metadata_mappings` maps metadata field names to their mappings and `index_settings`
    # holds further index settings; both apply only when the store creates its index.
    # Without an `embedding_service`, pass your own vectors to `add_texts` and `search`.
    class VectorStore
      METADATA_FIELD = "metadata"

      getter index : String

      @metadata_mappings : Hash(String, JSON::Any)?
      @index_settings : Hash(String, JSON::Any)?

      def initialize(@client : Elasticsearch::API::Client, *, @index : String,
                     @strategy : VectorStrategy, @embedding_service : EmbeddingService? = nil,
                     @text_field : String = "text_field", @vector_field : String = "vector_field",
                     metadata_mappings = nil, index_settings = nil)
        # Rejects lists, wildcards and names that would change the request path.
        Elasticsearch::API::Utils.__single_name(@index, "index")
        if @index.starts_with?('_') || @index.starts_with?('-')
          raise ArgumentError.new("Argument 'index' must not start with '_' or '-'")
        end
        fields = [@text_field, @vector_field]
        if fields.uniq.size != 2 || fields.any? { |f| f.empty? || f == METADATA_FIELD || f.includes?('.') || f.starts_with?('_') }
          raise ArgumentError.new("Arguments 'text_field' and 'vector_field' must be distinct top-level field names other than 'metadata'")
        end
        @metadata_mappings = json_object(metadata_mappings, "metadata_mappings")
        unless @metadata_mappings.try(&.values.all?(&.as_h?)) != false
          raise ArgumentError.new("Each 'metadata_mappings' value must be a JSON object")
        end
        @index_settings = json_object(index_settings, "index_settings")
      end

      # Indexes the texts and returns their ids (random UUIDs unless `ids` is given).
      # An existing document with the same id is replaced.
      #
      # The index is created with the strategy's mapping if it does not exist; an existing
      # index is used as it is. Pass `create_index: false` to skip the check.
      #
      # Pass `vectors`, one per text, to index them instead of embedding the texts.
      #
      # Raises `BulkIndexError` when documents are rejected and `BulkRequestError` when a
      # whole request fails. Other documents may already be indexed, so pass your own `ids`
      # if you need to retry without creating duplicates.
      def add_texts(texts : Array(String), metadata : Array? = nil, ids : Array(String)? = nil,
                    *, refresh : Bool = true, create_index : Bool = true,
                    vectors : Array(Array(Float64))? = nil) : Array(String)
        if metadata && metadata.size != texts.size
          raise ArgumentError.new("Argument 'metadata' must have one entry per text")
        end
        if ids && ids.size != texts.size
          raise ArgumentError.new("Argument 'ids' must have one entry per text")
        end
        ids = ids ? ids.dup : texts.map { UUID.random.to_s }
        check_ids(ids)
        if ids.uniq.size != ids.size
          raise ArgumentError.new("Argument 'ids' must not contain duplicates")
        end
        check_vectors(vectors, texts.size) if vectors
        return ids if texts.empty?

        # Everything is validated and serialized before the first request.
        vectors ||= embed(texts)
        actions = texts.map_with_index do |text, i|
          source = {@text_field => JSON::Any.new(text), METADATA_FIELD => metadata_object(metadata, i)}
          source[@vector_field] = JSON.parse(vectors[i].to_json) if vectors
          BulkAction.new("index", id: ids[i], source: source)
        end

        ensure_index(vectors.try(&.first.size)) if create_index
        BulkIndexer.new(@client, index: @index, refresh: refresh ? "true" : nil).run(actions)
        ids
      end

      # Returns up to `k` hits, best first, without the vector field in `_source`.
      #
      # `filter` is a query clause, or an array of clauses, that hits must all match.
      # With `query_vector` the query is not embedded, and `query` can be left out unless
      # the strategy also matches the text (hybrid search).
      def search(query : String? = nil, k : Int32 = 4, filter = nil,
                 *, query_vector : Array(Float64)? = nil) : Array(JSON::Any)
        check_k(k)
        clauses = filter_clauses(filter)
        run_search(query, resolve_query_vector(query, query_vector), k, clauses)
      end

      # Like `search`, but fetches the `num_candidates` best hits and returns up to `k` of
      # them in maximal marginal relevance order, to avoid near-duplicates. See
      # `Elasticsearch::Helpers.maximal_marginal_relevance` for `lambda_mult`. Needs a
      # strategy that stores dense vectors.
      def max_marginal_relevance_search(query : String? = nil, k : Int32 = 4, num_candidates : Int32 = 20,
                                        lambda_mult : Number = 0.5, filter = nil,
                                        *, query_vector : Array(Float64)? = nil) : Array(JSON::Any)
        unless @strategy.needs_embeddings?
          raise ArgumentError.new("Maximal marginal relevance needs a strategy that stores vectors")
        end
        check_k(k)
        unless k <= num_candidates <= 10_000
          raise ArgumentError.new("Argument 'num_candidates' must be between 'k' and 10000")
        end
        unless 0 <= lambda_mult <= 1
          raise ArgumentError.new("Argument 'lambda_mult' must be between 0 and 1")
        end
        clauses = filter_clauses(filter)
        vector = resolve_query_vector(query, query_vector).not_nil!

        # The `fields` option returns vectors on 8.x, and on 9.2+ where `_source` omits them.
        hits = run_search(query, vector, num_candidates, clauses, fields: [@vector_field])
        vectors = hits.map { |hit| take_vector(hit) }
        Elasticsearch::Helpers.maximal_marginal_relevance(vector, vectors, k, lambda_mult).map { |i| hits[i] }
      end

      # Deletes the documents with these ids and returns how many existed. Unknown ids
      # are ignored; any other failure raises `BulkIndexError`.
      def delete(ids : Array(String), *, refresh : Bool = true) : Int32
        check_ids(ids)
        return 0 if ids.empty?
        actions = ids.map { |id| BulkAction.new("delete", id: id) }
        indexer = BulkIndexer.new(@client, index: @index, refresh: refresh ? "true" : nil, raise_on_error: false)
        result = indexer.run(actions)
        failed = result.errors.reject { |item| item["delete"]["result"]?.try(&.as_s?) == "not_found" }
        raise BulkIndexError.new(failed, result.success_count) unless failed.empty?
        result.success_count
      end

      # Deletes the documents that match `filter`, a query clause or an array of clauses
      # as in `search`, and returns how many were deleted.
      #
      # A nil or empty filter raises `ArgumentError`, so this never deletes everything.
      # Raises `Elasticsearch::Error` when Elasticsearch reports failures or a timeout;
      # other matching documents may already be deleted by then.
      def delete(*, filter, refresh : Bool = true) : Int32
        clauses = filter_clauses(filter)
        if clauses.empty? || clauses.any?(&.as_h.empty?)
          raise ArgumentError.new("Argument 'filter' must not be empty")
        end
        body = {"query" => {"bool" => {"filter" => clauses}}}
        arguments = {:index => @index, :body => body}
        response = refresh ? @client.delete_by_query(arguments.merge({:refresh => true})) : @client.delete_by_query(arguments)
        result = response.as(JSON::Any)
        failures = result["failures"].as_a
        timed_out = result["timed_out"].as_bool
        if timed_out || !failures.empty?
          reason = failures.empty? ? "it timed out" : "#{failures.size} failures, the first: #{failures.first.to_json}"
          raise Elasticsearch::Error.new("Delete by query on '#{@index}' was incomplete after deleting " \
                                         "#{result["deleted"]} documents: #{reason}")
        end
        result["deleted"].as_i
      end

      private def check_ids(ids : Array(String)) : Nil
        raise ArgumentError.new("Argument 'ids' must not contain empty ids") if ids.any?(&.empty?)
      end

      private def embedder : EmbeddingService
        @embedding_service || raise ArgumentError.new("This strategy needs an 'embedding_service', or pass the vectors")
      end

      private def check_k(k : Int32) : Nil
        raise ArgumentError.new("Argument 'k' must be between 1 and 10000") unless 1 <= k <= 10_000
      end

      # The vector to search with, nil when the strategy uses none. Raises when the
      # arguments do not give the strategy what it needs.
      private def resolve_query_vector(query : String?, vector : Array(Float64)?) : Array(Float64)?
        unless @strategy.needs_embeddings?
          raise ArgumentError.new("This strategy uses no vectors, so 'query_vector' is not accepted") if vector
          raise ArgumentError.new("This strategy needs the query text") unless query
          return
        end
        if vector
          if query.nil? && @strategy.needs_query_text?
            raise ArgumentError.new("Hybrid search needs the query text as well as 'query_vector'")
          end
        else
          raise ArgumentError.new("Pass the query text or a 'query_vector'") unless query
          vector = embedder.embed_query(query)
        end
        raise ArgumentError.new("The query vector must not be empty") if vector.empty?
        vector
      end

      private def run_search(query : String?, vector : Array(Float64)?, size : Int32,
                             filter : Array(JSON::Any), fields : Array(String)? = nil) : Array(JSON::Any)
        body = @strategy.search_body(query || "", vector, size, filter, @text_field, @vector_field)
        body["size"] = JSON::Any.new(size.to_i64)
        # Elasticsearch 9.2+ leaves vectors out of _source by default; do the same on 8.x.
        body["_source"] = JSON.parse({"excludes" => [@vector_field]}.to_json)
        body["fields"] = JSON.parse(fields.to_json) if fields

        # Partial results would silently drop hits, so shard failures must raise.
        response = @client.search({:index => @index, :body => body, :allow_partial_search_results => false})
        response.as(JSON::Any)["hits"]["hits"].as_a
      end

      # Removes the vector from the hit's `fields` and returns it.
      private def take_vector(hit : JSON::Any) : Array(Float64)
        fields = hit["fields"]?.try(&.as_h)
        values = fields.try(&.delete(@vector_field))
        unless fields && values
          raise Elasticsearch::Error.new("Hit '#{hit["_id"]?}' has no '#{@vector_field}' vector")
        end
        hit.as_h.delete("fields") if fields.empty?
        values.as_a.map { |value| value.as_i64?.try(&.to_f) || value.as_f }
      end

      private def check_vectors(vectors : Array(Array(Float64)), count : Int32) : Nil
        unless @strategy.needs_embeddings?
          raise ArgumentError.new("This strategy uses no vectors, so 'vectors' is not accepted")
        end
        raise ArgumentError.new("Argument 'vectors' must have one entry per text") unless vectors.size == count
        unless vectors.all? { |v| !v.empty? && v.size == vectors.first.size }
          raise ArgumentError.new("Argument 'vectors' must be non-empty and of equal length")
        end
      end

      private def json_object(value, name : String) : Hash(String, JSON::Any)?
        parsed = JSON.parse(value.to_json)
        return if parsed.raw.nil?
        parsed.as_h? || raise ArgumentError.new("Argument '#{name}' must be a JSON object")
      end

      private def embed(texts : Array(String)) : Array(Array(Float64))?
        return unless @strategy.needs_embeddings?
        vectors = embedder.embed_documents(texts)
        unless vectors.size == texts.size
          raise ArgumentError.new("The embedding service returned #{vectors.size} vectors for #{texts.size} texts")
        end
        dimensions = vectors.first.size
        unless dimensions > 0 && vectors.all? { |v| v.size == dimensions }
          raise ArgumentError.new("The embedding service returned empty or unequal vectors")
        end
        vectors
      end

      private def metadata_object(metadata : Array?, position : Int32) : JSON::Any
        value = metadata ? JSON.parse(metadata[position].to_json) : JSON::Any.new(nil)
        return JSON.parse("{}") if value.raw.nil?
        raise ArgumentError.new("Each 'metadata' entry must be a JSON object") unless value.as_h?
        value
      end

      private def filter_clauses(filter) : Array(JSON::Any)
        value = JSON.parse(filter.to_json)
        return [] of JSON::Any if value.raw.nil?
        clauses = value.as_a? || [value]
        unless clauses.all?(&.as_h?)
          raise ArgumentError.new("Argument 'filter' must be a query clause or an array of clauses")
        end
        clauses
      end

      private def ensure_index(dimensions : Int32?) : Nil
        return if @client.indices.exists({:index => @index})
        # Merged before the strategy sets anything up, so that a conflict changes nothing.
        merged = merged_definition(dimensions) if @metadata_mappings || @index_settings
        @strategy.before_index_creation(@client, @text_field, @vector_field)
        body = merged || @strategy.index_definition(@text_field, @vector_field, dimensions)
        @client.indices.create({:index => @index, :body => body})
      rescue ex : Elasticsearch::BadRequestError
        # Another writer created it between the two requests.
        raise ex unless ex.error_type == "resource_already_exists_exception"
      end

      # The strategy's definition with `metadata_mappings` and `index_settings` added.
      private def merged_definition(dimensions : Int32?) : Hash(String, JSON::Any)
        definition = @strategy.index_definition(@text_field, @vector_field, dimensions)
        body = JSON.parse(definition.to_json).as_h
        if extra = @metadata_mappings
          node = body
          {"mappings", "properties", METADATA_FIELD, "properties"}.each do |key|
            node = (node[key] ||= JSON::Any.new({} of String => JSON::Any)).as_h
          end
          node.merge!(extra)
        end
        if settings = @index_settings
          merged = body["settings"]?.try { |own| flat_settings(own.as_h) } || {} of String => JSON::Any
          flat_settings(settings).each do |key, value|
            if merged.keys.any? { |own| own == key || own.starts_with?("#{key}.") || key.starts_with?("#{own}.") }
              raise ArgumentError.new("Argument 'index_settings' must not set '#{key}', which the strategy sets")
            end
            merged[key] = value
          end
          body["settings"] = JSON::Any.new(merged)
        end
        body
      end

      # Settings can be nested or dotted, with or without the `index.` prefix; this gives
      # them one spelling, so that they can be compared.
      private def flat_settings(settings : Hash(String, JSON::Any), prefix : String = "",
                                into = {} of String => JSON::Any) : Hash(String, JSON::Any)
        settings.each do |key, value|
          name = "#{prefix}#{key}"
          if nested = value.as_h?
            flat_settings(nested, "#{name}.", into)
          else
            into[name.lchop("index.")] = value
          end
        end
        into
      end
    end
  end
end
