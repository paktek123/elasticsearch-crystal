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

  it "renders the other metric and bucket aggregations" do
    {
      A.cardinality(:user, precision_threshold: 100) => %({"cardinality":{"field":"user","precision_threshold":100}}),
      A.value_count("price") => %({"value_count":{"field":"price"}}),
      A.stats("price") => %({"stats":{"field":"price"}}),
      A.extended_stats("price", sigma: 3) => %({"extended_stats":{"field":"price","sigma":3}}),
      A.percentiles("ms", percents: [50, 99]) => %({"percentiles":{"field":"ms","percents":[50,99]}}),
      A.top_hits(size: 1, _source: ["title"]) => %({"top_hits":{"size":1,"_source":["title"]}}),
      A.histogram("price", interval: 10) => %({"histogram":{"field":"price","interval":10}}),
      A.range("price", [{to: 5}, {from: 5}], keyed: true) => %({"range":{"field":"price","ranges":[{"to":5},{"from":5}],"keyed":true}}),
      A.date_range("at", [{from: "now-1M"}]) => %({"date_range":{"field":"at","ranges":[{"from":"now-1M"}]}}),
      A.missing("price") => %({"missing":{"field":"price"}}),
      A.significant_terms("tag", size: 3) => %({"significant_terms":{"field":"tag","size":3}}),
      A.filter(Q.term("s", "y")) => %({"filter":#{TERM}}),
      A.filters({hit: Q.match("title", "x")}, other_bucket_key: "rest") => %({"filters":{"filters":{"hit":#{MATCH}},"other_bucket_key":"rest"}}),
      A.filters({"a b" => Q.term("s", "y") & Q.match("title", "x")}) => %({"filters":{"filters":{"a b":{"bool":{"must":[#{TERM},#{MATCH}]}}}}}),
      A.nested(:comments) => %({"nested":{"path":"comments"}}),
      A.reverse_nested => %({"reverse_nested":{}}),
      A.reverse_nested(path: "comments") => %({"reverse_nested":{"path":"comments"}}),
      A.global => %({"global":{}}),
      A.composite([{genre: A.terms("genre")}], size: 2) => %({"composite":{"sources":[{"genre":{"terms":{"field":"genre"}}}],"size":2}}),
      A.raw(:rare_terms, {field: "tag"}, max_doc_count: 2) => %({"rare_terms":{"field":"tag","max_doc_count":2}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the further metric aggregations" do
    {
      A.top_metrics("price", sort: {year: "desc"}, size: 2) => %({"top_metrics":{"metrics":{"field":"price"},"sort":{"year":"desc"},"size":2}}),
      A.top_metrics([:price, {field: "n", missing: 0}], sort: "_score") => %({"top_metrics":{"metrics":[{"field":"price"},{"field":"n","missing":0}],"sort":"_score"}}),
      A.weighted_avg(value: "grade", weight: {field: "w", missing: 1}, format: "0") => %({"weighted_avg":{"value":{"field":"grade"},"weight":{"field":"w","missing":1},"format":"0"}}),
      A.percentile_ranks("ms", [100, 500], keyed: false) => %({"percentile_ranks":{"field":"ms","values":[100,500],"keyed":false}}),
      A.median_absolute_deviation("ms", compression: 100) => %({"median_absolute_deviation":{"field":"ms","compression":100}}),
      A.boxplot("ms") => %({"boxplot":{"field":"ms"}}),
      A.string_stats(:tag, show_distribution: true) => %({"string_stats":{"field":"tag","show_distribution":true}}),
      A.rate(unit: "month") => %({"rate":{"unit":"month"}}),
      A.rate(:price, mode: "value_count") => %({"rate":{"field":"price","mode":"value_count"}}),
      A.roaring_bitmap("id", missing: 0) => %({"roaring_bitmap":{"field":"id","missing":0}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the further bucket aggregations" do
    {
      A.multi_terms(["genre", :year], size: 3)                 => %({"multi_terms":{"terms":[{"field":"genre"},{"field":"year"}],"size":3}}),
      A.multi_terms(["genre", {field: "lang", missing: "en"}]) => %({"multi_terms":{"terms":[{"field":"genre"},{"field":"lang","missing":"en"}]}}),
      A.auto_date_histogram("at", buckets: 10)                 => %({"auto_date_histogram":{"field":"at","buckets":10}}),
      A.rare_terms("tag", max_doc_count: 2)                    => %({"rare_terms":{"field":"tag","max_doc_count":2}}),
      A.significant_text("body", size: 3)                      => %({"significant_text":{"field":"body","size":3}}),
      A.categorize_text("message")                             => %({"categorize_text":{"field":"message"}}),
      A.sampler(shard_size: 100)                               => %({"sampler":{"shard_size":100}}),
      A.random_sampler(0.1, seed: 7)                           => %({"random_sampler":{"probability":0.1,"seed":7}}),
      A.geohash_grid("location", precision: 3)                 => %({"geohash_grid":{"field":"location","precision":3}}),
      A.geotile_grid("location", precision: 8)                 => %({"geotile_grid":{"field":"location","precision":8}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the pipeline aggregations" do
    {
      A.avg_bucket("m>s", gap_policy: "skip") => %({"avg_bucket":{"buckets_path":"m>s","gap_policy":"skip"}}),
      A.sum_bucket("m>s") => %({"sum_bucket":{"buckets_path":"m>s"}}),
      A.min_bucket("m>s") => %({"min_bucket":{"buckets_path":"m>s"}}),
      A.max_bucket("m>s") => %({"max_bucket":{"buckets_path":"m>s"}}),
      A.derivative("s", unit: "day") => %({"derivative":{"buckets_path":"s","unit":"day"}}),
      A.cumulative_sum("s") => %({"cumulative_sum":{"buckets_path":"s"}}),
      A.bucket_script({t: "s"}, "params.t * 2", format: "0") => %({"bucket_script":{"buckets_path":{"t":"s"},"script":"params.t * 2","format":"0"}}),
      A.bucket_selector({"t" => "s"}, {source: "params.t > 1"}) => %({"bucket_selector":{"buckets_path":{"t":"s"},"script":{"source":"params.t > 1"}}}),
      A.bucket_sort(sort: [{s: "desc"}], size: 3) => %({"bucket_sort":{"sort":[{"s":"desc"}],"size":3}}),
      A.stats_bucket("m>s") => %({"stats_bucket":{"buckets_path":"m>s"}}),
      A.percentiles_bucket("m>s", percents: [50]) => %({"percentiles_bucket":{"buckets_path":"m>s","percents":[50]}}),
      A.moving_fn("s", "MovingFunctions.max(values)", window: 3, shift: 1) => %({"moving_fn":{"buckets_path":"s","script":"MovingFunctions.max(values)","window":3,"shift":1}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the geo aggregations" do
    {
      A.geo_bounds(:location, wrap_longitude: false) => %({"geo_bounds":{"field":"location","wrap_longitude":false}}),
      A.geo_centroid("location") => %({"geo_centroid":{"field":"location"}}),
      A.geo_distance("location", origin: "52.3,4.9", ranges: [{to: 5}, {from: 5}], unit: "km") => %({"geo_distance":{"field":"location","origin":"52.3,4.9","ranges":[{"to":5},{"from":5}],"unit":"km"}}),
      A.geohex_grid("location", precision: 4) => %({"geohex_grid":{"field":"location","precision":4}}),
      A.geo_line(point: "location", sort: :at) => %({"geo_line":{"point":{"field":"location"},"sort":{"field":"at"}}}),
      A.geo_line(point: {field: "location"}, sort: {field: "at"}, size: 10) => %({"geo_line":{"point":{"field":"location"},"sort":{"field":"at"},"size":10}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the IP, sampling, matrix and join aggregations" do
    {
      A.ip_range("ip", [{to: "10.0.0.5"}, {mask: "10.0.0.0/25"}], keyed: true) => %({"ip_range":{"field":"ip","ranges":[{"to":"10.0.0.5"},{"mask":"10.0.0.0/25"}],"keyed":true}}),
      A.ip_prefix("ip", prefix_length: 24, is_ipv6: false) => %({"ip_prefix":{"field":"ip","prefix_length":24,"is_ipv6":false}}),
      A.variable_width_histogram("price", buckets: 2) => %({"variable_width_histogram":{"field":"price","buckets":2}}),
      A.adjacency_matrix({a: Q.term("s", "y"), b: Q.match("title", "x")}, separator: "|") => %({"adjacency_matrix":{"filters":{"a":#{TERM},"b":#{MATCH}},"separator":"|"}}),
      A.adjacency_matrix({"a" => Q.term("s", "y")}) => %({"adjacency_matrix":{"filters":{"a":#{TERM}}}}),
      A.diversified_sampler("author", shard_size: 50) => %({"diversified_sampler":{"field":"author","shard_size":50}}),
      A.children(:answer) => %({"children":{"type":"answer"}}),
      A.parent("answer") => %({"parent":{"type":"answer"}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders the further pipeline aggregations" do
    {
      A.extended_stats_bucket("m>s", sigma: 3)        => %({"extended_stats_bucket":{"buckets_path":"m>s","sigma":3}}),
      A.cumulative_cardinality("users")               => %({"cumulative_cardinality":{"buckets_path":"users"}}),
      A.serial_diff("s", lag: 7)                      => %({"serial_diff":{"buckets_path":"s","lag":7}}),
      A.normalize("s", method: "percent_of_sum")      => %({"normalize":{"buckets_path":"s","method":"percent_of_sum"}}),
      A.moving_percentiles("p", window: 10, shift: 1) => %({"moving_percentiles":{"buckets_path":"p","window":10,"shift":1}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "nests a sub-aggregation in the new bucket aggregations" do
    render A.ip_prefix("ip", prefix_length: 24).aggs("area", A.geo_bounds("location")),
      %({"ip_prefix":{"field":"ip","prefix_length":24},"aggs":{"area":{"geo_bounds":{"field":"location"}}}})
  end

  it "nests a pipeline aggregation inside a filtered bucket" do
    per_year = A.histogram("year", interval: 1).aggs("sales", A.sum("price")).aggs("total", A.cumulative_sum("sales"))
    render A.filter(Q.term("s", "y")).aggs("per_year", per_year),
      %({"filter":#{TERM},"aggs":{"per_year":{"histogram":{"field":"year","interval":1},) +
      %("aggs":{"sales":{"sum":{"field":"price"}},"total":{"cumulative_sum":{"buckets_path":"sales"}}}}}})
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
    render search.knn("vec", "PczMzT9mZmYAAAAA", k: 2),
      %({"knn":{"field":"vec","query_vector":"PczMzT9mZmYAAAAA","k":2}})

    two = one.knn("other", k: 1, filter: [Q.term("s", "y")], query_vector_builder: {text_embedding: {model_id: "m", model_text: "t"}})
    second = %({"field":"other","k":1,"filter":[#{TERM}],"query_vector_builder":{"text_embedding":{"model_id":"m","model_text":"t"}}})
    render two, %({"knn":[#{first},#{second}]})
    render one, %({"knn":#{first}})
  end

  it "renders highlight, adding fields on repeated calls" do
    one = search.highlight("title", fragment_size: 50)
    two = one.highlight(:summary, "body").highlight(pre_tags: ["<b>"], post_tags: ["</b>"])
    render two, %({"highlight":{"fields":{"title":{"fragment_size":50},"summary":{},"body":{}},) +
                %("pre_tags":["<b>"],"post_tags":["</b>"]}})
    render two.highlight("title"),
      %({"highlight":{"fields":{"title":{},"summary":{},"body":{}},"pre_tags":["<b>"],"post_tags":["</b>"]}})
    render one, %({"highlight":{"fields":{"title":{"fragment_size":50}}}})
  end

  it "renders post_filter, collapse and rescore" do
    one = search.post_filter(Q.term("s", "y"))
    render one, %({"post_filter":#{TERM}})
    render one.post_filter(Q.match("title", "x")), %({"post_filter":{"bool":{"must":[#{TERM},#{MATCH}]}}})
    render one, %({"post_filter":#{TERM}})

    render search.collapse(:genre, inner_hits: {name: "top", size: 2}),
      %({"collapse":{"field":"genre","inner_hits":{"name":"top","size":2}}})

    first = %({"window_size":20,"query":{"rescore_query":#{MATCH},"query_weight":0.5}})
    rescored = search.rescore(Q.match("title", "x"), window_size: 20, query_weight: 0.5)
    render rescored, %({"rescore":[#{first}]})
    render rescored.rescore(Q.term("s", "y")), %({"rescore":[#{first},{"query":{"rescore_query":#{TERM}}}]})
    render rescored, %({"rescore":[#{first}]})
  end

  it "renders search_after, track_total_hits and min_score" do
    render search.search_after([2021, "a", nil]), %({"search_after":[2021,"a",null]})
    render search.search_after(JSON.parse(%([1,"b"]))), %({"search_after":[1,"b"]})
    render search.track_total_hits(false), %({"track_total_hits":false})
    render search.track_total_hits(true).track_total_hits(100), %({"track_total_hits":100})
    render search.min_score(1.5), %({"min_score":1.5})
  end

  it "renders fields, script_fields, runtime_mappings and suggest" do
    render search.fields("a").fields("title", {field: "at", format: "yyyy"}),
      %({"fields":["title",{"field":"at","format":"yyyy"}]})

    scripted = search.script_fields(double: "doc['p'].value * 2")
    render scripted.script_fields("a.b": {script: {source: "1"}}),
      %({"script_fields":{"double":{"script":"doc['p'].value * 2"},"a.b":{"script":{"source":"1"}}}})
    render scripted, %({"script_fields":{"double":{"script":"doc['p'].value * 2"}}})

    runtime = search.runtime_mappings(day: {type: "keyword"})
    render runtime.runtime_mappings("a.b": {type: "long"}),
      %({"runtime_mappings":{"day":{"type":"keyword"},"a.b":{"type":"long"}}})
    render runtime, %({"runtime_mappings":{"day":{"type":"keyword"}}})

    spelling = search.suggest("spelling", "crystl", term: {field: "title"})
    first = %("spelling":{"text":"crystl","term":{"field":"title"}})
    render spelling.suggest(:auto, prefix: "cr", completion: {field: "s"}),
      %({"suggest":{#{first},"auto":{"prefix":"cr","completion":{"field":"s"}}}})
    render spelling, %({"suggest":{#{first}}})
  end

  it "renders retriever, passing through what the server rejects" do
    standard = %({"standard":{"query":#{TERM}}})
    one = search.retriever({standard: {query: Q.term("s", "y")}})
    render one, %({"retriever":#{standard}})
    render one.retriever({"knn" => {"field" => "v"}}), %({"retriever":{"knn":{"field":"v"}}})
    render one.query(Q.match("title", "x")).sort("a"), %({"query":#{MATCH},"sort":["a"],"retriever":#{standard}})
    render one, %({"retriever":#{standard}})
  end

  it "sets other body fields with extra" do
    one = search.extra(explain: true, timeout: "1s", stats: nil)
    render one, %({"explain":true,"timeout":"1s"})
    render one.extra(explain: false), %({"explain":false,"timeout":"1s"})
    render one, %({"explain":true,"timeout":"1s"})
    expect_raises(ArgumentError, "'size'") { search.extra(size: 1) }
    expect_raises(ArgumentError, "'_source'") { search.extra(_source: false) }
  end

  it "never changes the receiver" do
    base = search.query(Q.match("title", "x")).aggs("a", A.avg("price")).sort("a")
    before = base.to_json
    base.filter(Q.exists("s")).exclude(Q.exists("t")).query(Q.match_none).sort("b").source(false)
      .size(1).from(1).aggs("b", A.sum("price")).knn("vec", [1.0], k: 1)
    base.highlight("title").post_filter(Q.exists("s")).collapse("s").rescore(Q.match_all).search_after([1])
      .track_total_hits(true).min_score(1).fields("s").script_fields(a: "1").runtime_mappings(b: {type: "long"})
      .suggest("c", "d").retriever({standard: {} of String => String}).extra(explain: true)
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
