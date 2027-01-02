require "./support/fake_transport"

private alias Q = Elasticsearch::DSL::Q
private alias A = Elasticsearch::DSL::A

private def render(object, json : String)
  JSON.parse(object.to_json).should eq JSON.parse(json)
end

private TERM = %({"term":{"s":"y"}})

describe Elasticsearch::DSL::A do
  it "renders the cartesian, matrix, frequent item set and time series aggregations" do
    {
      A.cartesian_bounds(:location)                                            => %({"cartesian_bounds":{"field":"location"}}),
      A.cartesian_centroid("location")                                         => %({"cartesian_centroid":{"field":"location"}}),
      A.matrix_stats([:price, "year"], mode: "avg")                            => %({"matrix_stats":{"fields":["price","year"],"mode":"avg"}}),
      A.frequent_item_sets([:genre, {field: "author", exclude: "x"}], size: 3) => %({"frequent_item_sets":{"fields":[{"field":"genre"},{"field":"author","exclude":"x"}],"size":3}}),
      A.frequent_item_sets(["genre"], filter: Q.term("s", "y"))                => %({"frequent_item_sets":{"fields":[{"field":"genre"}],"filter":#{TERM}}}),
      A.time_series                                                            => %({"time_series":{}}),
      A.time_series(size: 5, keyed: true)                                      => %({"time_series":{"size":5,"keyed":true}}),
    }.each { |aggregation, json| render aggregation, json }
  end

  it "renders t_test and scripted_metric" do
    render A.t_test(a: :before, b: "after", type: "paired"),
      %({"t_test":{"a":{"field":"before"},"b":{"field":"after"},"type":"paired"}})
    render A.t_test(a: {field: "ms", filter: Q.term("s", "y")}, b: {"field" => "ms", "filter" => Q.term("s", "y")}),
      %({"t_test":{"a":{"field":"ms","filter":#{TERM}},"b":{"field":"ms","filter":#{TERM}}}})
    render A.scripted_metric(map_script: "m", combine_script: "c", reduce_script: "r", init_script: nil),
      %({"scripted_metric":{"map_script":"m","combine_script":"c","reduce_script":"r"}})
    render A.scripted_metric(map_script: {source: "m"}, combine_script: "c", reduce_script: "r", init_script: "i", params: {n: 1}),
      %({"scripted_metric":{"map_script":{"source":"m"},"combine_script":"c","reduce_script":"r","init_script":"i","params":{"n":1}}})
  end

  it "renders the further pipeline aggregations" do
    {
      A.change_point("days>sales") => %({"change_point":{"buckets_path":"days>sales"}}),
      A.inference({cost: "avg_cost"}, model_id: "m") => %({"inference":{"buckets_path":{"cost":"avg_cost"},"model_id":"m"}}),
      A.bucket_correlation("r>_count", function: {count_correlation: {indicator: {expectations: [1.5], doc_count: 2}}}) => %({"bucket_correlation":{"buckets_path":"r>_count","function":{"count_correlation":{"indicator":{"expectations":[1.5],"doc_count":2}}}}}),
      A.bucket_count_ks_test("r>_count", alternative: ["less"]) => %({"bucket_count_ks_test":{"buckets_path":"r>_count","alternative":["less"]}}),
    }.each { |aggregation, json| render aggregation, json }
  end
end

describe Elasticsearch::DSL::Q do
  it "renders script queries" do
    render Q.script("true"), %({"script":{"script":"true"}})
    render Q.script({source: "params.a > 0", params: {a: 1}}, boost: 2),
      %({"script":{"script":{"source":"params.a > 0","params":{"a":1}},"boost":2}})
  end

  it "renders shape queries" do
    render Q.shape(:location, shape: "POINT (1 2)", relation: "within", ignore_unmapped: true),
      %({"shape":{"location":{"shape":"POINT (1 2)","relation":"within"},"ignore_unmapped":true}})
    render Q.shape("location", indexed_shape: {index: "shapes", id: "1"}),
      %({"shape":{"location":{"indexed_shape":{"index":"shapes","id":"1"}}}})
  end

  it "needs exactly one of shape: and indexed_shape:" do
    expect_raises(ArgumentError, "'shape'") { Q.shape("location") }
    expect_raises(ArgumentError, "'shape'") { Q.shape("location", shape: "POINT (1 2)", indexed_shape: {id: "1"}) }
  end
end
