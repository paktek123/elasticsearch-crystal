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

private RUNNING = %({"id":"q1","is_running":true,"columns":[],"values":[]})
private DONE    = %({"id":"q1","is_running":false,"columns":[{"name":"a"}],"values":[[1]]})

private def fake(*answers : String | Exception)
  client = Elasticsearch::Test::FakeClient.new
  answers.each do |answer|
    client.recorder.queued << (answer.is_a?(String) ? json_response(answer) : answer)
  end
  client
end

private def run(client, arguments = {:body => {"query" => "FROM idx"}}, timeout = nil)
  Elasticsearch::Helpers::ESQL.async_query(client, arguments, timeout: timeout)
end

private def calls(client)
  client.recorder.requests.map { |r| "#{r.method} #{r.path}" }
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

private struct UnionRow
  include JSON::Serializable

  getter value : Int32 | Bool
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

    it "describes a mismatch of a union by its types" do
      json = %({"columns":[{"name":"value"}],"values":[["sample"]]})
      error = expect_raises(Elasticsearch::Helpers::ESQL::RowError, /row 0 does not fit UnionRow: Couldn't parse \(.*UnionRow#value/m) { typed(json, UnionRow) }
      error.inspect_with_backtrace.should_not contain("sample")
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

  describe "esql.query_as" do
    it "asks for the JSON format when the response is text" do
      client = Elasticsearch::Test::FakeClient.new
      client.recorder.queued << Elasticsearch::API::Common::Response.new(200, "a\nsample\n", HTTP::Headers.new)
      error = expect_raises(ArgumentError, /JSON format/) { client.esql.query_as({:format => "csv", :body => {"query" => "ROW a = 1"}}) }
      error.message.to_s.should_not contain("sample")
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

describe "Elasticsearch::Helpers::ESQL.async_query" do
  it "makes no get call when the first request finishes" do
    client = fake(%({"is_running":false,"columns":[{"name":"a"}],"values":[[1]]}))
    Elasticsearch::Helpers::ESQL.to_records(run(client))[:records].first["a"].should eq 1
    calls(client).should eq ["POST _query/async"]
  end

  it "polls with wait_for_completion_timeout, then deletes the query" do
    client = fake(RUNNING, RUNNING, DONE)
    run(client, {:body => {"query" => "FROM idx"}, :drop_null_columns => true}).should eq JSON.parse(DONE)
    calls(client).should eq ["POST _query/async", "GET _query/async/q1", "GET _query/async/q1", "DELETE _query/async/q1"]
    client.recorder.requests[1].params.should eq({"wait_for_completion_timeout" => "10000ms", "drop_null_columns" => "true"})
  end

  it "raises with the id and deletes the query when the timeout passes" do
    client = fake(RUNNING)
    error = expect_raises(Elasticsearch::Helpers::ESQL::AsyncQueryTimeoutError, /q1/) do
      run(client, timeout: Time::Span.zero)
    end
    error.id.should eq "q1"
    calls(client).should eq ["POST _query/async", "DELETE _query/async/q1"]
  end

  it "bounds the server waits by the timeout" do
    client = fake(RUNNING, DONE)
    run(client, timeout: 500.milliseconds)
    JSON.parse(client.recorder.requests[0].body.to_s)["wait_for_completion_timeout"].should eq "500ms"
    client.recorder.requests[1].params["wait_for_completion_timeout"].rchop("ms").to_i.should be <= 500
  end

  it "deletes the query when a poll fails" do
    client = fake(RUNNING, Elasticsearch::BadRequestError.new(400))
    expect_raises(Elasticsearch::BadRequestError) { run(client) }
    calls(client).last.should eq "DELETE _query/async/q1"
  end

  it "keeps the result or the original error when the delete fails" do
    failure = Elasticsearch::NotFoundError.new(404)
    run(fake(RUNNING, DONE, failure)).should eq JSON.parse(DONE)
    expect_raises(Elasticsearch::BadRequestError) do
      run(fake(RUNNING, Elasticsearch::BadRequestError.new(400), failure))
    end
  end

  it "does not delete when keep_on_completion was requested" do
    [
      {:body => {"query" => "FROM idx"}, :keep_on_completion => true},
      {:body => {"query" => "FROM idx", "keep_on_completion" => true}},
      {:body => %({"query":"FROM idx","keep_on_completion":true})},
    ].each do |arguments|
      client = fake(RUNNING, DONE)
      Elasticsearch::Helpers::ESQL.async_query(client, arguments)
      calls(client).should eq ["POST _query/async", "GET _query/async/q1"]
    end
  end

  it "rejects non-JSON formats without a request" do
    client = fake("{}")
    expect_raises(ArgumentError, /format/) { run(client, {:body => {"query" => "FROM idx"}, :format => "csv"}) }
    client.recorder.requests.should be_empty
  end
end
