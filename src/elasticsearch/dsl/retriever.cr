require "json"

require "./query"

module Elasticsearch
  module DSL
    # One retriever, possibly with others nested in it. Build one with `DSL::R`.
    class Retriever
      include Renderable

      def initialize(@type : String, @params : Hash(String, JSON::Any))
      end

      def to_json(json : JSON::Builder) : Nil
        json.object do
          json.field(@type) { @params.to_json(json) }
        end
      end
    end

    # Retriever helpers for `Search#retriever`. Extra named arguments are passed on as
    # options (`filter:`, `min_score:`, `_name:`, `rank_window_size:`, ...); nil ones are
    # left out. `filter:` takes a `Q` query or an Array of them.
    #
    # ```
    # R = Elasticsearch::DSL::R
    # R.rrf([R.standard(Q.match("title", "crystal")), R.knn("vec", [0.1, 0.2], k: 5, num_candidates: 50)])
    # ```
    module R
      extend self

      # `query` is a `Q` query, or a Hash or NamedTuple written by hand.
      def standard(query : Query | Hash | NamedTuple | Nil = nil, **options) : Retriever
        build("standard", options, query: query)
      end

      # `query_vector` is an Array, or the base64 string that `Helpers.pack_dense_vector`
      # returns (Elasticsearch 9.4+). Pass `k:`, `num_candidates:`, etc. as named arguments,
      # and `query_vector_builder:` instead of a vector to have the cluster build one.
      def knn(field, query_vector : Array | String | Nil = nil, **options) : Retriever
        build("knn", options, field: field.to_s, query_vector: query_vector)
      end

      # Each entry is a retriever, or `{retriever: r, weight: 2}` to weight it
      # (Elasticsearch 9.2+). Without entries, pass `query:` and optionally `fields:`.
      def rrf(retrievers : Array? = nil, **options) : Retriever
        build("rrf", options, retrievers: retrievers.try(&.map { |entry| rrf_entry(entry) }))
      end

      # Each entry is a retriever, or `{retriever: r, weight: 2, normalizer: "minmax"}`.
      # Without entries, pass `query:`, `normalizer:` and optionally `fields:`.
      def linear(retrievers : Array? = nil, **options) : Retriever
        build("linear", options, retrievers: retrievers.try(&.map { |entry| linear_entry(entry) }))
      end

      def text_similarity_reranker(retriever : Retriever, *, field, inference_text, **options) : Retriever
        build("text_similarity_reranker", options,
          retriever: retriever, field: field.to_s, inference_text: inference_text)
      end

      # `R.rescorer(r, rescore: {window_size: 50, query: {rescore_query: Q.match("title", "x")}})`
      def rescorer(retriever : Retriever, *, rescore, **options) : Retriever
        build("rescorer", options, retriever: retriever, rescore: rescore)
      end

      def rule(retriever : Retriever, *, ruleset_ids, match_criteria, **options) : Retriever
        build("rule", options, retriever: retriever, ruleset_ids: ruleset_ids, match_criteria: match_criteria)
      end

      # Needs `ids:` or `docs:`, such as `[{_index: "books", _id: "1"}]`.
      def pinned(retriever : Retriever, *, ids : Array? = nil, docs : Array? = nil, **options) : Retriever
        build("pinned", options, retriever: retriever, ids: ids, docs: docs)
      end

      # Elasticsearch 9.3+ (preview). `type` is `"mmr"`, which also needs `lambda:`.
      def diversify(retriever : Retriever, *, type, field, **options) : Retriever
        build("diversify", options, retriever: retriever, type: type, field: field.to_s)
      end

      # Any other retriever type, with `params` (a Hash, NamedTuple or JSON object) as its body.
      # `type` and `params` are sent as given, so don't take them from untrusted input.
      def raw(type, params, **options) : Retriever
        body = DSL.json(params).as_h? || raise ArgumentError.new("The params of a '#{type}' retriever must be an object")
        Retriever.new(type.to_s, DSL.object(options).merge(body))
      end

      # `{kind: {...body, ...options}}`, leaving out the nil values.
      private def build(kind : String, options : NamedTuple, **body) : Retriever
        Retriever.new(kind, DSL.object(options).merge(DSL.object(body)))
      end

      # An unweighted entry is sent bare, which every version with `rrf` accepts.
      private def rrf_entry(retriever : Retriever) : JSON::Any
        DSL.json(retriever)
      end

      private def rrf_entry(entry : NamedTuple) : JSON::Any
        component = component(entry, {"retriever", "weight"})
        component.has_key?("weight") ? JSON::Any.new(component) : component["retriever"]
      end

      # Unlike `rrf`, `linear` needs the `retriever` wrapper on every entry.
      private def linear_entry(retriever : Retriever) : JSON::Any
        DSL.json({retriever: retriever})
      end

      private def linear_entry(entry : NamedTuple) : JSON::Any
        JSON::Any.new(component(entry, {"retriever", "weight", "normalizer"}))
      end

      # A misspelt key would otherwise be dropped or only be rejected by the server.
      private def component(entry : NamedTuple, keys : Tuple) : Hash(String, JSON::Any)
        component = DSL.object(entry)
        unless component.has_key?("retriever") && component.each_key.all? { |key| keys.includes?(key) }
          raise ArgumentError.new("An entry takes a retriever and may take #{keys.to_a[1..].join(", ")}")
        end
        component
      end
    end
  end
end
