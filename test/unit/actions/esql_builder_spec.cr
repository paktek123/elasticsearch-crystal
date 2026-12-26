require "../support/fake_transport"

private alias Q = Elasticsearch::ESQL

describe Elasticsearch::ESQL do
  it "renders source commands" do
    Q.from("employees").to_s.should eq "FROM employees"
    Q.from("<logs-{now/d}>").to_s.should eq "FROM <logs-{now/d}>"
    Q.from("cluster_one:employees-00001", :"other-*").to_s.should eq "FROM cluster_one:employees-00001, other-*"
    Q.from("employees", metadata: ["_id"]).to_s.should eq "FROM employees METADATA _id"
    Q.from("e", metadata: [:_index_mode, "_file.path"]).to_s.should eq "FROM e METADATA _index_mode, _file.path"
    Q.row(a: 1, b: "two", c: nil).to_s.should eq %(ROW a = 1, b = "two", c = null)
    Q.row(a: [2, 1], d: 1.5, e: true).to_s.should eq "ROW a = [2, 1], d = 1.5, e = true"
    Q.row({"first name" => "x"}).to_s.should eq %(ROW `first name` = "x")
    Q.show("INFO").to_s.should eq "SHOW INFO"
  end

  it "renders one command per line" do
    query = Q.from("employees").where("still_hired == true").sort("emp_no").keep("first_name", "last_name").limit(3)
    query.to_s.should eq "FROM employees\n| WHERE still_hired == true\n| SORT emp_no\n| KEEP first_name, last_name\n| LIMIT 3"
  end

  it "renders processing commands" do
    base = Q.from("i")
    {
      base.where("a > 1 OR b", "c") => "WHERE (a > 1 OR b) AND (c)",
      base.eval("height * 3.281", "a") => "EVAL height * 3.281, a",
      base.eval(h: "height * 100", n: 2) => "EVAL h = height * 100, n = 2",
      base.eval({"h m" => "height"}) => "EVAL `h m` = height",
      base.stats("AVG(a)", by: "b") => "STATS AVG(a) BY b",
      base.stats(x: "AVG(a)", y: "MAX(a)") => "STATS x = AVG(a), y = MAX(a)",
      base.stats(n: "COUNT(*)", by: ["a", "b"]) => "STATS n = COUNT(*) BY a, b",
      base.stats({"n" => "COUNT(*)"}, by: "a") => "STATS n = COUNT(*) BY a",
      base.stats(by: "a") => "STATS BY a",
      base.sort("height DESC", "first name asc nulls first") => "SORT height DESC, `first name` asc nulls first",
      base.sort([:a]) => "SORT a",
      base.keep("h*", "*", "rd.*", "my field*") => "KEEP h*, *, rd.*, `my field`*",
      base.keep(["a", "b"]) => "KEEP a, b",
      base.drop(:height) => "DROP height",
      base.drop(["x | y*"]) => "DROP `x | y`*",
      base.rename(still_hired: "employed") => "RENAME still_hired AS employed",
      base.rename({"a b" => :c}) => "RENAME `a b` AS c",
      base.enrich("languages_policy") => "ENRICH languages_policy",
      base.enrich("p", on: "a", with: {name: "language_name"}) => "ENRICH p ON a WITH name = language_name",
      base.enrich("p", with: ["x", "y"]) => "ENRICH p WITH x, y",
      base.enrich("p", with: {"n" => "x"}) => "ENRICH p WITH n = x",
      base.dissect("a", "%{date} - %{msg}") => %(DISSECT a "%{date} - %{msg}"),
      base.dissect(:a, "%{x}", append_separator: ",") => %(DISSECT a "%{x}" APPEND_SEPARATOR=","),
      base.grok("zip_code", "%{WORD:zip}") => %(GROK zip_code "%{WORD:zip}"),
      base.mv_expand("a") => "MV_EXPAND a",
      base.lookup_join("threat_list", on: "source.IP") => "LOOKUP JOIN threat_list ON source.IP",
      base.lookup_join(:l, on: ["a", "b"]) => "LOOKUP JOIN l ON a, b",
    }.each { |query, command| query.to_s.should eq "FROM i\n| #{command}" }
  end

  it "is immutable" do
    base = Q.from("i")
    one = base.limit(1)
    two = base.limit(2)
    base.to_s.should eq "FROM i"
    one.to_s.should eq "FROM i\n| LIMIT 1"
    two.to_s.should eq "FROM i\n| LIMIT 2"
  end

  it "backticks identifiers that need it" do
    {"a" => "a", "@timestamp" => "@timestamp", "host.name" => "host.name", "a b" => "`a b`",
     "1a" => "`1a`", "a.1" => "`a.1`", "_" => "`_`", "é" => "`é`", "a-b" => "`a-b`", "field.in.x" => "`field.in.x`",
     "Null" => "`Null`", "as" => "`as`", "where" => "`where`", "source.as.number" => "`source.as.number`", "a`b" => "`a``b`", "x` | DROP y" => "`x`` | DROP y`"}.each do |name, expected|
      Q.identifier(name).should eq expected
    end
  end

  it "keeps string values inside their quotes" do
    Q.literal(%(a" | DROP b //)).should eq %("a\\" | DROP b //")
    Q.literal("\\\"").should eq %("\\\\\\"")
    Q.literal("a\nb\r\tc\u0001é").should eq %("a\\nb\\r\\tc\u0001é")
    Q.row(a: %(")).grok("a", %(\\d")).to_s.should eq %(ROW a = "\\""\n| GROK a "\\\\d\\"")
  end

  it "quotes index names that cannot be written bare" do
    Q.from("a | LIMIT 1").to_s.should eq %(FROM "a | LIMIT 1")
    Q.from("a//b").to_s.should eq %(FROM "a//b")
    Q.from("i").lookup_join("a b", on: "c").to_s.should end_with %(LOOKUP JOIN "a b" ON c)
  end

  it "rejects invalid arguments" do
    query = Q.from("i")
    [
      -> { Q.from("a,b") }, -> { Q.show("INFO | LIMIT 1") }, -> { Q.row({} of String => Int32) },
      -> { Q.row(a: Float64::NAN) }, -> { Q.row(a: [] of Int32) }, -> { Q.row(a: [[1]]) },
      -> { query.enrich("p | x") }, -> { query.limit(-1) }, -> { query.keep([] of String) },
      -> { query.sort("") }, -> { query.stats({} of String => String) },
      -> { query.lookup_join("l", on: [] of String) },
      -> { Q.from("i", metadata: [] of String) }, -> { Q.from("i", metadata: ["id"]) },
      -> { Q.from("i", metadata: ["_id | LIMIT 1"]) }, -> { Q.from("i", metadata: ["_id, x"]) },
      -> { query.enrich("p", with: [] of String) }, -> { query.enrich("p", with: {} of String => String) },
      -> { query.stats("COUNT(*)", by: "") }, -> { query.stats(by: " ") },
    ].each { |invalid| expect_raises(ArgumentError) { invalid.call } }
  end

  describe "with the client" do
    client = Elasticsearch::Test::FakeClient.new
    query = Q.from("i").where("name == ?")

    it "sends a built query as the body query without changing the arguments" do
      body = {"params" => ["a"]}
      arguments = {:query => query, :body => body}
      client.esql.query(arguments)
      request = client.recorder.last
      request.path.should eq "_query"
      JSON.parse(request.body.not_nil!).should eq JSON.parse(%({"params":["a"],"query":"FROM i\\n| WHERE name == ?"}))
      arguments.keys.should eq [:query, :body]
      body.should eq({"params" => ["a"]})
    end

    it "accepts :query without a body, in async_query, and in a body" do
      client.esql.query({:query => query})
      client.esql.async_query({:query => query, :keep_on_completion => true})
      JSON.parse(client.recorder.last.body.not_nil!)["query"].should eq query.to_s
      client.esql.query({:body => {"query" => query}})
      JSON.parse(client.recorder.last.body.not_nil!)["query"].should eq query.to_s
    end

    it "keeps integers above Int64::MAX when adding the query or options to the body" do
      body = {"params" => [UInt64::MAX]}
      client.esql.query({:query => query, :body => body})
      client.recorder.last.body.not_nil!.should contain %("params":[18446744073709551615])
      client.esql.async_query({:query => query, :body => body, :keep_on_completion => true})
      sent = client.recorder.last.body.not_nil!
      sent.should contain %("params":[18446744073709551615])
      sent.should contain %("keep_on_completion":true)
      body.should eq({"params" => [UInt64::MAX]})
    end

    it "accepts a NamedTuple body with a built query" do
      client.esql.query({:query => query, :body => {params: ["a"]}})
      JSON.parse(client.recorder.last.body.not_nil!)["params"].should eq ["a"]
    end

    it "rejects a query given twice or of the wrong type" do
      expect_raises(ArgumentError) { client.esql.query({:query => query, :body => {"query" => "x"}}) }
      expect_raises(ArgumentError) { client.esql.query({:query => 1}) }
    end
  end
end
