require "./support/fake_transport"

private alias Q = Elasticsearch::DSL::Q
private alias A = Elasticsearch::DSL::A

private def render(object, json : String)
  JSON.parse(object.to_json).should eq JSON.parse(json)
end

private def search
  Elasticsearch::DSL::Search.new
end

private MATCH = %({"match":{"title":"x"}})
private TERM  = %({"term":{"s":"y"}})

describe Elasticsearch::DSL::A do
  it "renders each aggregation" do
    render A.terms("genre", size: 5, missing: nil), %({"terms":{"field":"genre","size":5}})
    render A.date_histogram(:at, calendar_interval: "month"), %({"date_histogram":{"field":"at","calendar_interval":"month"}})
    render A.avg("price"), %({"avg":{"field":"price"}})
    render A.sum("price"), %({"sum":{"field":"price"}})
    render A.min("price"), %({"min":{"field":"price"}})
    render A.max("price", missing: 0), %({"max":{"field":"price","missing":0}})
  end

  it "nests sub-aggregations without changing the parent" do
    parent = A.terms("genre")
    nested = parent.aggs("per_year", A.date_histogram("at", calendar_interval: "year").aggs(:total, A.sum("price")))
    render nested, %({"terms":{"field":"genre"},"aggs":{"per_year":{"date_histogram":{"field":"at","calendar_interval":"year"},) +
                   %("aggs":{"total":{"sum":{"field":"price"}}}}}})
    render parent, %({"terms":{"field":"genre"}})
  end
end

describe Elasticsearch::DSL::Search do
  it "is empty by default" do
    render search, "{}"
  end

  it "ANDs queries, filters and exclusions" do
    query = Q.match("title", "x")
    filter = Q.term("s", "y")
    render search.query(query), %({"query":#{MATCH}})
    render search.filter(filter), %({"query":{"bool":{"filter":[#{TERM}]}}})
    render search.exclude(filter), %({"query":{"bool":{"filter":[{"bool":{"must_not":[#{TERM}]}}]}}})
    render search.query(query).filter(filter), %({"query":{"bool":{"must":[#{MATCH}],"filter":[#{TERM}]}}})
    render search.filter(filter).query(query), %({"query":{"bool":{"must":[#{MATCH}],"filter":[#{TERM}]}}})
    render search.query(query | filter).filter(filter),
      %({"query":{"bool":{"should":[#{MATCH},#{TERM}],"filter":[#{TERM}],"minimum_should_match":1}}})
  end

  it "renders sort, source and paging" do
    render search.sort("-year", "title", {"price" => {"mode" => "min"}}).size(5).from(10),
      %({"sort":[{"year":{"order":"desc"}},"title",{"price":{"mode":"min"}}],"from":10,"size":5})
    render search.sort("a").sort(:b), %({"sort":["b"]})
    render search.sort("a").sort, "{}"
    render search.source(false), %({"_source":false})
    render search.source(["a", "b.*"]), %({"_source":["a","b.*"]})
    render search.source(includes: ["a"]), %({"_source":{"includes":["a"]}})
    render search.source(excludes: "b"), %({"_source":{"excludes":"b"}})
  end

  it "renders aggregations and knn" do
    render search.aggs("genre", A.terms("genre")).aggs(:price, A.avg("price")),
      %({"aggs":{"genre":{"terms":{"field":"genre"}},"price":{"avg":{"field":"price"}}}})

    one = search.knn("vec", [0.5_f32, 1.0_f32], k: 2, num_candidates: 10, filter: Q.term("s", "y"))
    first = %({"field":"vec","query_vector":[0.5,1.0],"k":2,"num_candidates":10,"filter":#{TERM}})
    render one, %({"knn":#{first}})

    two = one.knn("other", k: 1, filter: [Q.term("s", "y")], query_vector_builder: {text_embedding: {model_id: "m", model_text: "t"}})
    second = %({"field":"other","k":1,"filter":[#{TERM}],"query_vector_builder":{"text_embedding":{"model_id":"m","model_text":"t"}}})
    render two, %({"knn":[#{first},#{second}]})
    render one, %({"knn":#{first}})
  end

  it "never changes the receiver" do
    base = search.query(Q.match("title", "x")).aggs("a", A.avg("price")).sort("a")
    before = base.to_json
    base.filter(Q.exists("s")).exclude(Q.exists("t")).query(Q.match_none).sort("b").source(false)
      .size(1).from(1).aggs("b", A.sum("price")).knn("vec", [1.0], k: 1)
    base.to_json.should eq before
    base.to_h.should eq JSON.parse(before).as_h
  end

  it "is accepted as the body of client.search without changing the arguments" do
    client = Elasticsearch::Test::FakeClient.new
    body = search.query(Q.match("title", "x")).size(3)
    arguments = {:index => "books", :type => "_doc", :body => body}

    2.times { client.search(arguments) }

    arguments.should eq({:index => "books", :type => "_doc", :body => body})
    client.recorder.requests.size.should eq 2
    client.recorder.last.path.should eq "books/_search"
    client.recorder.last.params.should be_empty
    JSON.parse(client.recorder.last.body.not_nil!).should eq JSON.parse(%({"query":#{MATCH},"size":3}))
  end
end
