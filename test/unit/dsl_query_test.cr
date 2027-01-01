require "spec"
require "json"
require "../../src/elasticsearch/dsl"

private alias Q = Elasticsearch::DSL::Q

private def render(query, json : String)
  JSON.parse(query.to_json).should eq JSON.parse(json)
end

private A_ = Q.term("t", "a")
private B_ = Q.term("t", "b")
private C_ = Q.term("t", "c")
private D_ = Q.term("t", "d")

private TA = %({"term":{"t":"a"}})
private TB = %({"term":{"t":"b"}})
private TC = %({"term":{"t":"c"}})
private TD = %({"term":{"t":"d"}})

# Whether a document holding `terms` matches, following Elasticsearch's `bool` rules.
# A bool with only `should` clauses needs one of them even with minimum_should_match 0.
private def matches?(query : JSON::Any, terms : Set(String)) : ::Bool
  name, body = query.as_h.first
  case name
  when "term"       then terms.includes?(body["t"].as_s)
  when "match_all"  then true
  when "match_none" then false
  else
    list = ->(key : String) { body[key]?.try(&.as_a) || [] of JSON::Any }
    required = list.call("must") + list.call("filter")
    should = list.call("should")
    count = should.count { |q| matches?(q, terms) }
    minimum = body["minimum_should_match"]?.try(&.as_i) || 0
    minimum = 1 if required.empty? && !should.empty? && minimum < 1
    required.all? { |q| matches?(q, terms) } &&
      list.call("must_not").none? { |q| matches?(q, terms) } &&
      count >= minimum
  end
end

private DOCUMENTS = (0..15).map do |mask|
  Set(String).new(["a", "b", "c", "d"].each_with_index.select { |(_, i)| mask.bit(i) == 1 }.map(&.[0]).to_a)
end

private def truth(query) : Array(::Bool)
  json = JSON.parse(query.to_json)
  DOCUMENTS.map { |terms| matches?(json, terms) }
end

private def samples : Array(Elasticsearch::DSL::Query)
  list = [A_, B_, Q.match_all, Q.match_none, Q.bool] of Elasticsearch::DSL::Query
  list << (A_ & B_) << (C_ | D_) << ~A_ << ~(A_ & B_) << (~C_ & ~D_)
  list << Q.bool(should: [A_, B_, C_], minimum_should_match: 2)
  list << Q.bool(should: [A_, B_], minimum_should_match: 0)
  list << Q.bool(must: D_, should: [A_, B_])
  list << Q.bool(filter: D_, should: [A_, B_, C_], minimum_should_match: 2)
  list << Q.bool(must_not: A_, should: [B_, C_])
  list << Q.bool(should: [A_, B_], minimum_should_match: 3)
  list << Q.bool(must: A_, minimum_should_match: 1)
  list << Q.bool(should: [C_, D_], boost: 2)
  list
end

describe Elasticsearch::DSL::Q do
  it "renders the leaf queries" do
    render Q.match_all, %({"match_all":{}})
    render Q.match_all(boost: 2), %({"match_all":{"boost":2}})
    render Q.match_none, %({"match_none":{}})
    render Q.match("title", "crystal"), %({"match":{"title":"crystal"}})
    render Q.match(:title, "a b", operator: "and", fuzziness: nil), %({"match":{"title":{"query":"a b","operator":"and"}}})
    render Q.match_phrase("title", "a b"), %({"match_phrase":{"title":"a b"}})
    render Q.match_phrase("title", "a b", slop: 1), %({"match_phrase":{"title":{"query":"a b","slop":1}}})
    render Q.multi_match("x", ["title^2", "body"]), %({"multi_match":{"query":"x","fields":["title^2","body"]}})
    render Q.multi_match("x", [:title], type: "phrase"), %({"multi_match":{"query":"x","fields":["title"],"type":"phrase"}})
    render Q.term("n", 3), %({"term":{"n":3}})
    render Q.term("s", "x", boost: 1.5), %({"term":{"s":{"value":"x","boost":1.5}}})
    render Q.terms("s", ["x", "y"]), %({"terms":{"s":["x","y"]}})
    render Q.terms("n", {1, 2}, boost: 2), %({"terms":{"n":[1,2],"boost":2}})
    render Q.range("year", gte: 2000, lt: 2010, gt: nil), %({"range":{"year":{"gte":2000,"lt":2010}}})
    render Q.range("at", lte: Time.utc(2020, 1, 2), format: "strict_date_time"),
      %({"range":{"at":{"lte":"2020-01-02T00:00:00Z","format":"strict_date_time"}}})
    render Q.exists(:title), %({"exists":{"field":"title"}})
    render Q.prefix("s", "cr"), %({"prefix":{"s":"cr"}})
    render Q.prefix("s", "cr", case_insensitive: true), %({"prefix":{"s":{"value":"cr","case_insensitive":true}}})
    render Q.wildcard("s", "c*l"), %({"wildcard":{"s":"c*l"}})
    render Q.wildcard("s", "c?l", boost: 2), %({"wildcard":{"s":{"value":"c?l","boost":2}}})
    render Q.ids(["1", "2"]), %({"ids":{"values":["1","2"]}})
  end

  it "renders the compound queries" do
    render Q.constant_score(A_), %({"constant_score":{"filter":#{TA}}})
    render Q.constant_score(A_, boost: 2), %({"constant_score":{"filter":#{TA},"boost":2}})
    render Q.dis_max([A_, B_], tie_breaker: 0.5), %({"dis_max":{"queries":[#{TA},#{TB}],"tie_breaker":0.5}})
    render Q.dis_max([Q.bool]), %({"dis_max":{"queries":[{"bool":{}}]}})
    render Q.boosting(positive: A_, negative: B_, negative_boost: 0.5, boost: 2),
      %({"boosting":{"positive":#{TA},"negative":#{TB},"negative_boost":0.5,"boost":2}})
    render Q.function_score(A_, functions: [{filter: B_, weight: 2}], score_mode: "sum"),
      %({"function_score":{"query":#{TA},"functions":[{"filter":#{TB},"weight":2}],"score_mode":"sum"}})
    render Q.script_score(A_, script: {source: "1"}, min_score: 1),
      %({"script_score":{"query":#{TA},"script":{"source":"1"},"min_score":1}})
  end

  it "renders the joining queries" do
    render Q.nested(:comments, A_, score_mode: "max"), %({"nested":{"path":"comments","query":#{TA},"score_mode":"max"}})
    render Q.has_child("answer", A_, min_children: 2), %({"has_child":{"type":"answer","query":#{TA},"min_children":2}})
    render Q.has_parent("question", A_, score: true), %({"has_parent":{"parent_type":"question","query":#{TA},"score":true}})
  end

  it "renders the full text and term level queries" do
    render Q.match_phrase_prefix("title", "a b"), %({"match_phrase_prefix":{"title":"a b"}})
    render Q.match_phrase_prefix("title", "a b", slop: 1), %({"match_phrase_prefix":{"title":{"query":"a b","slop":1}}})
    render Q.match_bool_prefix(:title, "a b"), %({"match_bool_prefix":{"title":"a b"}})
    render Q.match_bool_prefix("title", "a b", operator: "and"), %({"match_bool_prefix":{"title":{"query":"a b","operator":"and"}}})
    render Q.query_string("a AND b", default_field: "title"), %({"query_string":{"query":"a AND b","default_field":"title"}})
    render Q.simple_query_string("a + b", fields: ["title"]), %({"simple_query_string":{"query":"a + b","fields":["title"]}})
    render Q.fuzzy("s", "crystl"), %({"fuzzy":{"s":"crystl"}})
    render Q.fuzzy("s", "crystl", fuzziness: "AUTO"), %({"fuzzy":{"s":{"value":"crystl","fuzziness":"AUTO"}}})
    render Q.regexp("s", "cr.*"), %({"regexp":{"s":"cr.*"}})
    render Q.regexp("s", "cr.*", case_insensitive: true), %({"regexp":{"s":{"value":"cr.*","case_insensitive":true}}})
    object = JSON.parse(%({"value":"x"}))
    expect_raises(ArgumentError) { Q.match_phrase_prefix("f", object) }
    expect_raises(ArgumentError) { Q.match_bool_prefix("f", object) }
    expect_raises(ArgumentError) { Q.fuzzy("f", object) }
    expect_raises(ArgumentError) { Q.regexp("f", object) }
  end

  it "renders the vector and semantic queries" do
    render Q.knn(:vec, [1, 2], k: 3, num_candidates: 10, filter: A_),
      %({"knn":{"field":"vec","query_vector":[1,2],"k":3,"num_candidates":10,"filter":#{TA}}})
    render Q.knn("vec", "PczMzT9mZmYAAAAA", k: 3), %({"knn":{"field":"vec","query_vector":"PczMzT9mZmYAAAAA","k":3}})
    render Q.knn("vec", query_vector_builder: {text_embedding: {model_id: "m", model_text: "t"}}),
      %({"knn":{"field":"vec","query_vector_builder":{"text_embedding":{"model_id":"m","model_text":"t"}}}})
    render Q.semantic("body", "a b", boost: 2), %({"semantic":{"field":"body","query":"a b","boost":2}})
    render Q.sparse_vector("tokens", inference_id: "elser", query: "a b", prune: true),
      %({"sparse_vector":{"field":"tokens","inference_id":"elser","query":"a b","prune":true}})
  end

  it "renders the geo queries" do
    render Q.geo_distance("pin", {lat: 40, lon: -70}, distance: "10km", distance_type: "plane"),
      %({"geo_distance":{"distance":"10km","pin":{"lat":40,"lon":-70},"distance_type":"plane"}})
    render Q.geo_bounding_box(:pin, {top_left: [-74, 41], bottom_right: [-71, 40]}, boost: 2),
      %({"geo_bounding_box":{"pin":{"top_left":[-74,41],"bottom_right":[-71,40]},"boost":2}})
  end

  it "renders kql, combined_fields and more_like_this" do
    render Q.kql("title: crystal", default_field: "title"), %({"kql":{"query":"title: crystal","default_field":"title"}})
    render Q.combined_fields("a b", [:title, "body^2"], operator: "and"),
      %({"combined_fields":{"query":"a b","fields":["title","body^2"],"operator":"and"}})
    render Q.more_like_this("crystal"), %({"more_like_this":{"like":"crystal"}})
    render Q.more_like_this(["a", {_index: "books", _id: "1"}], fields: [:title], min_term_freq: 1),
      %({"more_like_this":{"like":["a",{"_index":"books","_id":"1"}],"fields":["title"],"min_term_freq":1}})
  end

  it "renders the term set and vector queries" do
    render Q.terms_set(:tags, {"a", "b"}, minimum_should_match_field: "required", boost: 2),
      %({"terms_set":{"tags":{"terms":["a","b"],"minimum_should_match_field":"required","boost":2}}})
    render Q.terms_set("tags", ["a"], minimum_should_match_script: {source: "1"}),
      %({"terms_set":{"tags":{"terms":["a"],"minimum_should_match_script":{"source":"1"}}}})
    render Q.terms_set("tags", ["a"], minimum_should_match: 1),
      %({"terms_set":{"tags":{"terms":["a"],"minimum_should_match":1}}})
    render Q.bitmap_terms(:id, "OjAAAA==", boost: 2), %({"bitmap_terms":{"field":"id","value":"OjAAAA==","boost":2}})
    render Q.dense_vector(:vec, [1, 2], similarity_function: "dot_product"),
      %({"dense_vector":{"field":"vec","query_vector":[1,2],"similarity_function":"dot_product"}})
    render Q.dense_vector("vec", "AAAA"), %({"dense_vector":{"field":"vec","query_vector":"AAAA"}})
    render Q.dense_vector("vec", query_vector_builder: {text_embedding: {model_id: "m", model_text: "t"}}),
      %({"dense_vector":{"field":"vec","query_vector_builder":{"text_embedding":{"model_id":"m","model_text":"t"}}}})
  end

  it "renders the specialized queries" do
    render Q.distance_feature(:at, origin: "now", pivot: "7d", boost: 2),
      %({"distance_feature":{"field":"at","origin":"now","pivot":"7d","boost":2}})
    render Q.rank_feature(:pagerank), %({"rank_feature":{"field":"pagerank"}})
    render Q.rank_feature("pagerank", saturation: {pivot: 8}),
      %({"rank_feature":{"field":"pagerank","saturation":{"pivot":8}}})
    render Q.pinned(A_, ids: ["1", "2"]), %({"pinned":{"organic":#{TA},"ids":["1","2"]}})
    render Q.pinned(A_, docs: [{_index: "books", _id: "1"}]),
      %({"pinned":{"organic":#{TA},"docs":[{"_index":"books","_id":"1"}]}})
    render Q.rule(A_, ruleset_ids: ["r"], match_criteria: {user_query: "x"}, boost: 2),
      %({"rule":{"organic":#{TA},"ruleset_ids":["r"],"match_criteria":{"user_query":"x"},"boost":2}})
    render Q.percolate(:query, document: {title: "x"}), %({"percolate":{"field":"query","document":{"title":"x"}}})
    render Q.percolate("query", documents: [{title: "x"}], name: "n"),
      %({"percolate":{"field":"query","documents":[{"title":"x"}],"name":"n"}})
    render Q.percolate("query", index: "books", id: "1"),
      %({"percolate":{"field":"query","index":"books","id":"1"}})
  end

  it "combines the third slice of queries with &, | and ~" do
    [
      Q.kql("a: b"), Q.bitmap_terms("n", "AAAA"), Q.dense_vector("v", [1]), Q.combined_fields("x", ["t"]),
      Q.more_like_this("x"), Q.terms_set("t", ["a"], minimum_should_match: 1),
      Q.distance_feature("at", origin: "now", pivot: "1d"), Q.rank_feature("r"), Q.pinned(A_, ids: ["1"]),
      Q.rule(A_, ruleset_ids: "r", match_criteria: {q: "x"}), Q.percolate("q", document: {t: "x"}),
    ].each do |query|
      json = query.to_json
      render query & A_, %({"bool":{"must":[#{json},#{TA}]}})
      render query | A_, %({"bool":{"should":[#{json},#{TA}]}})
      render ~query, %({"bool":{"must_not":[#{json}]}})
    end
  end

  it "renders raw queries, which combine like any other" do
    raw = Q.raw("kql", {query: "a: b"})
    kql = %({"kql":{"query":"a: b"}})
    render raw, kql
    render Q.raw(:kql, {"query" => "a: b"}, boost: 2), %({"kql":{"query":"a: b","boost":2}})
    render raw & A_, %({"bool":{"must":[#{kql},#{TA}]}})
    render raw | A_, %({"bool":{"should":[#{kql},#{TA}]}})
    render ~raw, %({"bool":{"must_not":[#{kql}]}})
    expect_raises(ArgumentError) { Q.raw("kql", "a: b") }
  end

  it "renders span queries" do
    a = Q.span_term("f", "a")
    b = Q.span_term(:f, "b")
    ta = %({"span_term":{"f":"a"}})
    tb = %({"span_term":{"f":"b"}})
    render a, ta
    render Q.span_term("f", "a", boost: 2), %({"span_term":{"f":{"value":"a","boost":2}}})
    render Q.span_near([a, b]), %({"span_near":{"clauses":[#{ta},#{tb}]}})
    render Q.span_near([a, b], slop: 0, in_order: false, boost: 2),
      %({"span_near":{"clauses":[#{ta},#{tb}],"slop":0,"in_order":false,"boost":2}})
    render Q.span_or([a, b], boost: 2), %({"span_or":{"clauses":[#{ta},#{tb}],"boost":2}})
    render Q.span_not(include: a, exclude: b, pre: 1),
      %({"span_not":{"include":#{ta},"exclude":#{tb},"pre":1}})
    render Q.span_first(a, end: 3), %({"span_first":{"match":#{ta},"end":3}})
    render Q.span_containing(big: a, little: b), %({"span_containing":{"big":#{ta},"little":#{tb}}})
    render Q.span_within(big: a, little: b), %({"span_within":{"big":#{ta},"little":#{tb}}})
    render Q.span_multi(Q.prefix("f", "a"), boost: 2), %({"span_multi":{"match":{"prefix":{"f":"a"}},"boost":2}})
    render Q.span_field_masking(:g, a), %({"span_field_masking":{"field":"g","query":#{ta}}})
  end

  it "renders intervals queries" do
    render Q.intervals("f", {match: {query: "a b", max_gaps: 2}}),
      %({"intervals":{"f":{"match":{"query":"a b","max_gaps":2}}}})
    render Q.intervals(:f, {"prefix" => {"prefix" => "a"}}, boost: 2),
      %({"intervals":{"f":{"prefix":{"prefix":"a"},"boost":2}}})
  end

  it "renders geo_shape queries" do
    point = {type: "point", coordinates: [1, 2]}
    render Q.geo_shape("loc", shape: point), %({"geo_shape":{"loc":{"shape":{"type":"point","coordinates":[1,2]}}}})
    render Q.geo_shape(:loc, indexed_shape: {index: "shapes", id: "1"}, relation: "within", ignore_unmapped: true),
      %({"geo_shape":{"loc":{"indexed_shape":{"index":"shapes","id":"1"},"relation":"within"},"ignore_unmapped":true}})
    expect_raises(ArgumentError) { Q.geo_shape("loc") }
    expect_raises(ArgumentError) { Q.geo_shape("loc", shape: point, indexed_shape: {id: "1"}) }
  end

  it "renders geo_grid queries" do
    render Q.geo_grid("loc", geohash: "u0"), %({"geo_grid":{"loc":{"geohash":"u0"}}})
    render Q.geo_grid(:loc, geotile: "6/32/22", boost: 2), %({"geo_grid":{"loc":{"geotile":"6/32/22"},"boost":2}})
    render Q.geo_grid("loc", geohex: "811fbffffffffff"), %({"geo_grid":{"loc":{"geohex":"811fbffffffffff"}}})
    expect_raises(ArgumentError) { Q.geo_grid("loc") }
    expect_raises(ArgumentError) { Q.geo_grid("loc", geohash: "u0", geotile: "6/32/22") }
    expect_raises(ArgumentError) { Q.geo_grid("loc", geohash: "u0", geohex: "811fbffffffffff") }
    expect_raises(ArgumentError) { Q.geo_grid("loc", geotile: "6/32/22", geohex: "811fbffffffffff") }
  end

  it "renders parent_id queries" do
    render Q.parent_id("answer", "1"), %({"parent_id":{"type":"answer","id":"1"}})
    render Q.parent_id(:answer, 1, ignore_unmapped: true),
      %({"parent_id":{"type":"answer","id":"1","ignore_unmapped":true}})
  end

  it "combines span, shape and parent_id queries like any other" do
    span = Q.span_term("f", "a")
    ta = %({"span_term":{"f":"a"}})
    parent = Q.parent_id("answer", "1")
    pid = %({"parent_id":{"type":"answer","id":"1"}})
    render span & parent, %({"bool":{"must":[#{ta},#{pid}]}})
    render span | parent, %({"bool":{"should":[#{ta},#{pid}]}})
    render ~span, %({"bool":{"must_not":[#{ta}]}})
  end

  it "combines the new queries with the existing ones" do
    render Q.nested("comments", A_) & ~Q.fuzzy("s", "x") & B_,
      %({"bool":{"must":[{"nested":{"path":"comments","query":#{TA}}},#{TB}],"must_not":[{"fuzzy":{"s":"x"}}]}})
  end

  it "renders bool queries" do
    render Q.bool, %({"bool":{}})
    render Q.bool(must: A_, should: [B_, C_], filter: [] of Elasticsearch::DSL::Query, must_not: D_,
      minimum_should_match: "50%", boost: 2),
      %({"bool":{"must":[#{TA}],"should":[#{TB},#{TC}],"must_not":[#{TD}],"minimum_should_match":"50%","boost":2}})
    render Q.bool(filter: [Q.bool(must: A_)]), %({"bool":{"filter":[{"bool":{"must":[#{TA}]}}]}})
  end

  it "escapes values and keeps its own copy of them" do
    values = [%(a"}},{"x)]
    query = Q.terms(%(f"ield), values)
    values << "later"
    query.to_h["terms"].as_h.should eq({ %(f"ield) => JSON.parse([%(a"}},{"x)].to_json) })
    query.to_h.clear
    query.to_h.size.should eq 1
  end

  it "rejects an object as the value of a field query" do
    # e.g. unconverted request input, which would otherwise set query options
    value = JSON.parse(%({"query":"","zero_terms_query":"all"}))
    expect_raises(ArgumentError) { Q.match("f", value) }
    expect_raises(ArgumentError) { Q.match_phrase("f", value) }
    expect_raises(ArgumentError) { Q.term("f", {value: "x"}) }
    expect_raises(ArgumentError) { Q.prefix("f", {"value" => ""}) }
    expect_raises(ArgumentError) { Q.wildcard("f", value, boost: 2) }
    render Q.match("f", JSON.parse(%("text"))), %({"match":{"f":"text"}})
  end

  it "combines with &" do
    render A_ & B_, %({"bool":{"must":[#{TA},#{TB}]}})
    render A_ & B_ & C_, %({"bool":{"must":[#{TA},#{TB},#{TC}]}})
    render A_ & (B_ & C_), %({"bool":{"must":[#{TA},#{TB},#{TC}]}})
    render (A_ | B_) & C_, %({"bool":{"must":[#{TC}],"should":[#{TA},#{TB}],"minimum_should_match":1}})
    render A_ & ~B_, %({"bool":{"must":[#{TA}],"must_not":[#{TB}]}})
    render (A_ | B_) & (C_ | D_),
      %({"bool":{"must":[{"bool":{"should":[#{TC},#{TD}],"minimum_should_match":1}}],"should":[#{TA},#{TB}],"minimum_should_match":1}})
    render Q.bool(should: A_) & Q.bool(should: B_), %({"bool":{"must":[#{TA},#{TB}]}})
    # An optional should stays at the top level, where it only affects scoring.
    render (A_ | B_) & Q.bool(must: C_, should: D_),
      %({"bool":{"must":[#{TC},{"bool":{"should":[#{TA},#{TB}],"minimum_should_match":1}}],"should":[#{TD}],"minimum_should_match":0}})
    render Q.bool(must: A_, should: B_) & Q.bool(must: C_, should: D_),
      %({"bool":{"must":[#{TA},#{TC}],"should":[#{TB},#{TD}],"minimum_should_match":0}})
    # Options such as boost stay on the query they were given to.
    render Q.bool(must: A_, boost: 2) & B_, %({"bool":{"must":[{"bool":{"must":[#{TA}],"boost":2}},#{TB}]}})
  end

  it "combines with |" do
    render A_ | B_, %({"bool":{"should":[#{TA},#{TB}]}})
    render A_ | B_ | C_, %({"bool":{"should":[#{TA},#{TB},#{TC}]}})
    render A_ | (B_ | C_), %({"bool":{"should":[#{TA},#{TB},#{TC}]}})
    render (A_ & B_) | C_, %({"bool":{"should":[{"bool":{"must":[#{TA},#{TB}]}},#{TC}]}})
  end

  it "negates with ~" do
    render ~A_, %({"bool":{"must_not":[#{TA}]}})
    render ~~A_, TA
    render ~(A_ | B_), %({"bool":{"must_not":[#{TA},#{TB}]}})
    render ~(A_ & B_), %({"bool":{"should":[{"bool":{"must_not":[#{TA}]}},{"bool":{"must_not":[#{TB}]}}]}})
    two = Q.bool(should: [A_, B_, C_], minimum_should_match: 2)
    render ~two, %({"bool":{"must_not":[{"bool":{"should":[#{TA},#{TB},#{TC}],"minimum_should_match":2}}]}})
  end

  it "treats match_all and match_none as identities" do
    (Q.match_all & A_).should be A_
    (A_ & Q.bool).should be A_
    (Q.match_none & A_).to_h.should eq Q.match_none.to_h
    (A_ | Q.match_all).to_h.should eq Q.match_all.to_h
    (Q.match_none | A_).should be A_
    (~Q.match_all).to_h.should eq Q.match_none.to_h
    (~Q.match_none).to_h.should eq Q.match_all.to_h
    (~Q.bool).to_h.should eq Q.match_none.to_h
  end

  it "keeps the meaning of every combination" do
    queries = samples
    queries.each do |x|
      truth(~x).should eq(truth(x).map { |v| !v })
      queries.each do |y|
        {x & y, ~x & y, x | ~y}.zip({ {false, false}, {true, false}, {false, true} }) do |combined, (negate_x, negate_y)|
          both = truth(x).zip(truth(y)).map { |(l, r)| {l != negate_x, r != negate_y} }
          expected = negate_y ? both.map { |(l, r)| l || r } : both.map { |(l, r)| l && r }
          truth(combined).should eq expected
        end
        # A third operand, to merge already merged queries.
        truth((x & y) & (x | C_)).should eq truth(x).zip(truth(y), truth(C_)).map { |(l, r, c)| l && r && (l || c) }
      end
    end
  end
end
