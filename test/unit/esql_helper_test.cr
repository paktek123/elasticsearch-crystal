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

private struct TypedRow
  include JSON::Serializable

  getter a : Int64

  @[JSON::Field(key: "b")]
  getter label : String?

  getter missing : String?
end

private struct HostRow
  include JSON::Serializable

  @[JSON::Field(key: "host.name")]
  getter host : String
end

private def typed(json : String, type : T.class, columnar = false) forall T
  Elasticsearch::Helpers::ESQL.to_records_as(T, JSON.parse(json), columnar: columnar)
end

describe Elasticsearch::Helpers::ESQL do
  describe ".to_records_as" do
    it "maps rows and columns, with renamed, nullable and missing columns" do
      [typed(ROWS, TypedRow), typed(COLUMNAR, TypedRow, columnar: true)].each do |rows|
        rows.map(&.a).should eq [1, 2, 3]
        rows.map(&.label).should eq ["x", nil, "z"]
        rows.map(&.missing).should eq [nil, nil, nil]
      end
    end

    it "matches a dotted column name as a plain key and ignores other columns" do
      json = %({"columns":[{"name":"host.name"},{"name":"extra"}],"values":[["web-1",1]]})
      typed(json, HostRow).map(&.host).should eq ["web-1"]
    end

    it "names the row and the cause of a type mismatch" do
      json = %({"columns":[{"name":"a"}],"values":[[1],["two"]]})
      error = expect_raises(Elasticsearch::Helpers::ESQL::RowError, /row 1 does not fit TypedRow: .*Int.*TypedRow#a/m) { typed(json, TypedRow) }
      error.row.should eq 1
      error.cause.should be_a(JSON::SerializableError)
    end

    it "raises for a missing column that is not nilable" do
      expect_raises(ArgumentError, /row 0 does not fit HostRow: Missing JSON attribute: host\.name/) { typed(ROWS, HostRow) }
    end

    it "rejects a csv String" do
      expect_raises(ArgumentError, /got String/) do
        Elasticsearch::Helpers::ESQL.to_records_as(TypedRow, "a\n1\n")
      end
    end
  end

  describe "esql.query_records_as" do
    it "runs the query and maps both layouts" do
      client = Elasticsearch::Test::FakeClient.new
      client.recorder.response = json_response(ROWS)
      client.esql.query_records_as(TypedRow, {:body => {"query" => "FROM idx"}}).map(&.label).should eq ["x", nil, "z"]
      client.recorder.last.path.should eq "_query"

      client.recorder.response = json_response(COLUMNAR)
      client.esql.query_records_as(TypedRow, {:body => {"query" => "FROM idx", "columnar" => true}}).map(&.a).should eq [1, 2, 3]
    end
  end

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
