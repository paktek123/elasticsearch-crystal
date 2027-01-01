require "./support/fake_transport"

private alias Q = Elasticsearch::DSL::Q
private alias R = Elasticsearch::DSL::R

private def render(object, json : String)
  JSON.parse(object.to_json).should eq JSON.parse(json)
end

private TERM  = %({"term":{"s":"y"}})
private INNER = %({"standard":{"query":#{TERM}}})

private def inner
  R.standard(Q.term("s", "y"))
end

describe Elasticsearch::DSL::R do
  it "renders each retriever" do
    {
      R.standard => %({"standard":{}}),
      inner => INNER,
      R.standard({term: {s: "y"}}, _name: "a") => %({"standard":{"query":#{TERM},"_name":"a"}}),
      R.standard(filter: [Q.term("s", "y")]) => %({"standard":{"filter":[#{TERM}]}}),
      R.knn(:vec, [1, 2], k: 1, filter: nil) => %({"knn":{"field":"vec","query_vector":[1,2],"k":1}}),
      R.knn("vec", "PczMzT9mZmYAAAAA", k: 1) => %({"knn":{"field":"vec","query_vector":"PczMzT9mZmYAAAAA","k":1}}),
      R.knn("vec", query_vector_builder: {a: 1}) => %({"knn":{"field":"vec","query_vector_builder":{"a":1}}}),
      R.rrf([inner, inner], rank_constant: 5) => %({"rrf":{"retrievers":[#{INNER},#{INNER}],"rank_constant":5}}),
      R.rrf(query: "q", fields: ["a"]) => %({"rrf":{"query":"q","fields":["a"]}}),
      R.linear(query: "q", normalizer: "minmax") => %({"linear":{"query":"q","normalizer":"minmax"}}),
      R.text_similarity_reranker(inner, field: :body, inference_text: "q", inference_id: "m") => %({"text_similarity_reranker":{"retriever":#{INNER},"field":"body","inference_text":"q","inference_id":"m"}}),
      R.rescorer(inner, rescore: {window_size: 5, query: {rescore_query: Q.term("s", "y")}}) => %({"rescorer":{"retriever":#{INNER},"rescore":{"window_size":5,"query":{"rescore_query":#{TERM}}}}}),
      R.rule(inner, ruleset_ids: ["r"], match_criteria: {q: "x"}) => %({"rule":{"retriever":#{INNER},"ruleset_ids":["r"],"match_criteria":{"q":"x"}}}),
      R.pinned(inner, ids: ["1"]) => %({"pinned":{"retriever":#{INNER},"ids":["1"]}}),
      R.pinned(inner, docs: [{_index: "i", _id: "1"}]) => %({"pinned":{"retriever":#{INNER},"docs":[{"_index":"i","_id":"1"}]}}),
      R.diversify(inner, type: "mmr", field: :vec, lambda: 0.5) => %({"diversify":{"retriever":#{INNER},"type":"mmr","field":"vec","lambda":0.5}}),
      R.raw(:other, {a: 1}, min_score: 2) => %({"other":{"a":1,"min_score":2}}),
    }.each { |retriever, json| render retriever, json }
    expect_raises(ArgumentError, "'other'") { R.raw("other", [1]) }
  end

  it "weights rrf and linear entries, wrapping every linear one" do
    render R.rrf([inner, {retriever: inner, weight: 2}, {retriever: inner}]),
      %({"rrf":{"retrievers":[#{INNER},{"retriever":#{INNER},"weight":2},#{INNER}]}})
    render R.linear([inner, {retriever: inner, weight: 2, normalizer: "l2_norm"}, {retriever: inner, weight: nil}]),
      %({"linear":{"retrievers":[{"retriever":#{INNER}},{"retriever":#{INNER},"weight":2,"normalizer":"l2_norm"},{"retriever":#{INNER}}]}})
    expect_raises(ArgumentError, "may take weight") { R.rrf([{retriever: inner, wieght: 2}]) }
    expect_raises(ArgumentError, "may take weight, normalizer") { R.linear([{weight: 2}]) }
  end

  it "renders a nested tree as the retriever of a search, leaving the parts unchanged" do
    text = R.standard(Q.match("title", "x"), filter: Q.term("s", "y"))
    fused = R.rrf([text, R.knn("vec", [1.0], k: 1)])
    before = {text.to_json, fused.to_json}
    base = Elasticsearch::DSL::Search.new
    search = base.retriever(R.pinned(R.linear([{retriever: fused, weight: 2}]), ids: ["1"], min_score: 1))

    standard = %({"standard":{"query":{"match":{"title":"x"}},"filter":#{TERM}}})
    rrf = %({"rrf":{"retrievers":[#{standard},{"knn":{"field":"vec","query_vector":[1.0],"k":1}}]}})
    render search, %({"retriever":{"pinned":{"retriever":{"linear":{"retrievers":[{"retriever":#{rrf},"weight":2}]}},"ids":["1"],"min_score":1}}})
    {text.to_json, fused.to_json}.should eq before
    base.to_json.should eq "{}"
    text.to_h.should eq JSON.parse(standard).as_h
  end
end
