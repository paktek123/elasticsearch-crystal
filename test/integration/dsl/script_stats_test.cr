require "../../spec_helper"

private alias Q = Elasticsearch::DSL::Q
private alias A = Elasticsearch::DSL::A

describe Elasticsearch::DSL::A do
  it "runs matrix_stats, scripted_metric, t_test and a script query" do
    client = Elasticsearch::Test.client
    index = "dsl_script_stats_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index, :body => {"mappings" => {"properties" => {
        "group"  => {"type" => "keyword"},
        "before" => {"type" => "integer"},
        "after"  => {"type" => "integer"},
      }}}})
      [{"a", 10, 12}, {"a", 20, 25}, {"b", 30, 31}, {"b", 40, 44}].each_with_index do |(group, before, after), i|
        body = {"group" => group, "before" => before, "after" => after}
        client.index({:index => index, :id => i.to_s, :body => body})
      end
      client.indices.refresh({:index => index})

      search = Elasticsearch::DSL::Search.new.size(0)
        .aggs("matrix", A.matrix_stats(["before", "after"]))
        .aggs("total", A.scripted_metric(
          init_script: "state.values = []",
          map_script: "state.values.add(doc['before'].value)",
          combine_script: "long sum = 0; for (v in state.values) { sum += v } return sum",
          reduce_script: "long sum = 0; for (s in states) { sum += s } return sum"))
        .aggs("paired", A.t_test(a: "before", b: "after", type: "paired"))
        .aggs("groups", A.t_test(
          a: {field: "before", filter: Q.term("group", "a")},
          b: {field: "before", filter: Q.term("group", "b")}))
      response = client.search({:index => index, :body => search}).as(JSON::Any)
      results = response["aggregations"]
      results["matrix"]["doc_count"].as_i.should eq 4
      results["total"]["value"].as_i.should eq 100
      {"paired", "groups"}.each { |name| results[name]["value"].as_f.should be_close(0.5, 0.5) }

      query = Q.script({source: "doc['after'].value - doc['before'].value > params.min", params: {min: 1}})
      response = client.search({:index => index, :body => Elasticsearch::DSL::Search.new.query(query)}).as(JSON::Any)
      response["hits"]["hits"].as_a.map(&.["_id"].as_s).sort.should eq ["0", "1", "3"]
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
