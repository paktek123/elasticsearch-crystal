require "spec"
require "./support/fake_transport"

private ROWS     = %({"columns":[{"name":"a","type":"long"},{"name":"b","type":"keyword"}],"values":[[1,"x"],[2,null],[3,"z"]]})
private COLUMNAR = %({"columns":[{"name":"a","type":"long"},{"name":"b","type":"keyword"}],"values":[[1,2,3],["x",null,"z"]]})
private DROPPED  = %({"all_columns":[{"name":"a","type":"long"},{"name":"gone","type":"null"},{"name":"b","type":"keyword"}],"columns":[{"name":"a","type":"long"},{"name":"b","type":"keyword"}],"values":[[1,"x"],[2,null],[3,"z"]]})

private def records(json : String, columnar = false)
  Elasticsearch::Helpers::ESQL.to_records(JSON.parse(json), columnar: columnar)
end

private def json_response(json : String)
  Elasticsearch::API::Common::Response.new(200, JSON.parse(json), HTTP::Headers.new)
end

private def expected
  JSON.parse(%([{"a":1,"b":"x"},{"a":2,"b":null},{"a":3,"b":"z"}])).as_a.map(&.as_h)
end

describe Elasticsearch::Helpers::ESQL do
  it "returns the columns and one Hash per row" do
    result = records(ROWS)
    result[:columns].map { |c| {c["name"].as_s, c["type"].as_s} }.should eq [{"a", "long"}, {"b", "keyword"}]
    result[:records].should eq expected
  end

  it "handles the columnar layout" do
    records(COLUMNAR, columnar: true)[:records].should eq expected
  end

  it "raises for a non-square columnar response without the flag" do
    expect_raises(ArgumentError, /pass columnar: true/) { records(COLUMNAR) }
  end

  it "cannot detect a square columnar response without the flag, so transposes it" do
    square = %({"columns":[{"name":"a"},{"name":"b"}],"values":[[1,2],[10,20]]})
    records(square)[:records].should eq JSON.parse(%([{"a":1,"b":2},{"a":10,"b":20}])).as_a.map(&.as_h)
    records(square, columnar: true)[:records].should eq JSON.parse(%([{"a":1,"b":10},{"a":2,"b":20}])).as_a.map(&.as_h)
  end

  it "uses columns, not all_columns, for drop_null_columns responses" do
    result = records(DROPPED)
    result[:columns].map(&.["name"].as_s).should eq ["a", "b"]
    result[:records].should eq expected
  end

  it "returns no records for empty results in either layout" do
    records(%({"columns":[{"name":"a","type":"long"}],"values":[]}))[:records].should be_empty
    records(%({"columns":[{"name":"a","type":"long"}],"values":[[]]}), columnar: true)[:records].should be_empty
    records(%({"columns":[{"name":"a","type":"long"}],"values":[]}), columnar: true)[:records].should be_empty
  end

  it "rejects a csv String" do
    expect_raises(ArgumentError, /Not an ES\|QL JSON response: got String/) do
      Elasticsearch::Helpers::ESQL.to_records("a,b\n1,x\n")
    end
  end

  it "rejects JSON that is not an ES|QL result" do
    [
      %([]),
      %({"error":{"type":"parsing_exception"},"status":400}),
      %({"columns":[{"name":"a"}],"rows":[[1]]}),
      %({"columns":[{}],"values":[]}),
      %({"columns":[{"name":"a"}],"values":[1]}),
      %({"columns":[{"name":"a"}],"values":[[1,2]]}),
    ].each do |json|
      expect_raises(ArgumentError, /Not an ES\|QL JSON response/) { records(json) }
    end
    expect_raises(ArgumentError, /one array per column/) { records(ROWS, columnar: true) }
  end

  describe "esql.query_records" do
    it "runs the query and returns records" do
      client = Elasticsearch::Test::FakeClient.new
      client.recorder.response = json_response(ROWS)
      result = client.esql.query_records({:body => {"query" => "FROM idx | KEEP a, b"}})

      result[:records].should eq expected
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "_query"
    end

    it "reads the columnar flag from the body" do
      client = Elasticsearch::Test::FakeClient.new
      client.recorder.response = json_response(COLUMNAR)
      result = client.esql.query_records({:body => {"query" => "FROM idx", "columnar" => true}})

      result[:records].should eq expected
    end
  end
end
