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

  it "renders promql" do
    esql = Elasticsearch::ESQL
    esql.promql("sum(rate(x))").to_s.should eq "PROMQL (sum(rate(x)))"
    esql.promql("up", name: :rate, index: ["metrics-*", "remote:m", "a b"], step: "1m30s",
      start: Time.utc(2026, 4, 1), end: "2026-04-01T01:00:00Z", scrape_interval: 15).to_s
      .should eq %(PROMQL index=metrics-*,remote:m,"a b" step=1m30s start="2026-04-01T00:00:00Z" end="2026-04-01T01:00:00Z" scrape_interval=15 rate=(up))
    esql.promql("up", index: "m", buckets: 50, start: 1775001600, end: 1775005200.5).to_s
      .should eq "PROMQL index=m buckets=50 start=1775001600 end=1775005200.5 (up)"
    esql.promql("up", step: 30, scrape_interval: "500ms").to_s.should eq "PROMQL step=30 scrape_interval=500ms (up)"
    esql.promql("up", time: Time.utc(2026, 4, 1, 1, 2, 3, nanosecond: 4_000_000)).to_s
      .should eq %(PROMQL time="2026-04-01T01:02:03.004Z" (up))
    esql.promql("up", name: "http rate").to_s.should eq "PROMQL `http rate`=(up)"
    esql.promql("up", name: "a.b").to_s.should eq "PROMQL `a.b`=(up)"
    esql.promql("up", step: "5m").ts_collapse.limit(1).to_s.should eq "PROMQL step=5m (up)\n| TS_COLLAPSE\n| LIMIT 1"
  end

  it "rejects bad promql arguments" do
    esql = Elasticsearch::ESQL
    expect_raises(ArgumentError, "expression") { esql.promql(" ") }
    expect_raises(ArgumentError, "not both") { esql.promql("up", step: "1m", buckets: 5) }
    expect_raises(ArgumentError, "cannot be combined") { esql.promql("up", time: 1, start: 1) }
    expect_raises(ArgumentError, "cannot be combined") { esql.promql("up", time: 1, end: 1) }
    expect_raises(ArgumentError, "cannot be combined") { esql.promql("up", time: 1, step: "1m") }
    expect_raises(ArgumentError, "cannot be combined") { esql.promql("up", time: 1, buckets: 5) }
    expect_raises(ArgumentError, "both start: and end:") { esql.promql("up", start: 1) }
    expect_raises(ArgumentError, "both start: and end:") { esql.promql("up", end: 1) }
    expect_raises(ArgumentError, "buckets") { esql.promql("up", buckets: 0) }
    expect_raises(ArgumentError, "at least one index") { esql.promql("up", index: [] of String) }
    expect_raises(ArgumentError, "index name") { esql.promql("up", index: "a,b") }
    ["", "0", "0m", "1.5m", "1s1m", "5 m", "5m\n", "m", "1m) | LIMIT 1", -1, 0, 1.5].each do |bad|
      expect_raises(ArgumentError, "promql step") { esql.promql("up", step: bad) }
      expect_raises(ArgumentError, "promql scrape_interval") { esql.promql("up", scrape_interval: bad) }
    end
    expect_raises(ArgumentError, "promql time") { esql.promql("up", time: Float64::NAN) }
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

  it "renders a hybrid search" do
    query = Q.from("books", metadata: ["_id", "_index", "_score"])
      .fork(
        Q.branch.where(%(title : "crystal")).sort("_score DESC").limit(10),
        Q.branch.where(%(body : "crystal")).limit(10))
      .fuse.sort("_score DESC").limit(5)
    query.to_s.should eq "FROM books METADATA _id, _index, _score\n" \
                         "| FORK (WHERE title : \"crystal\" | SORT _score DESC | LIMIT 10) (WHERE body : \"crystal\" | LIMIT 10)\n" \
                         "| FUSE\n| SORT _score DESC\n| LIMIT 5"
  end

  it "rejects bad forks" do
    base = Q.from("i")
    branch = Q.branch.limit(1)
    expect_raises(ArgumentError) { base.fork([] of Q::Query) }
    expect_raises(ArgumentError) { base.fork(Array.new(9, branch)) }
    expect_raises(ArgumentError) { base.fork(Q.branch) }
    expect_raises(ArgumentError) { base.fork(Q.from("j").limit(1)) }
    expect_raises(ArgumentError) { base.fork(branch).fork(branch) }
    expect_raises(ArgumentError) { base.fork(Q.branch.fork(branch)) }
    base.fork(Array.new(8, branch)).to_s.scan("(LIMIT 1)").size.should eq 8
  end

  it "renders fuse, rerank, completion and mmr" do
    base = Q.from("i")
    {
      base.fuse("rrf") => "FUSE RRF",
      base.fuse(:linear, score_by: "s", group_by: "g", key_by: ["a b", "c"],
        with: {weights: {"fork1" => 0.7}, normalizer: "minmax"}) => %(FUSE LINEAR SCORE BY s GROUP BY g KEY BY `a b`, c WITH {"weights": {"fork1": 0.7}, "normalizer": "minmax"}),
      base.fuse(key_by: :_id, with: {"rank_constant" => 20}) => %(FUSE KEY BY _id WITH {"rank_constant": 20}),
      base.rerank(%(say "hi"), on: "title") => %(RERANK "say \\"hi\\"" ON title),
      base.rerank("q", on: ["a", "b c"], inference_id: %(x"y), column: "my score", timeout: "1m") => %(RERANK `my score` = "q" ON a, `b c` WITH {"inference_id": "x\\"y", "timeout": "1m"}),
      base.completion("question", inference_id: "llm") => %(COMPLETION question WITH {"inference_id": "llm"}),
      base.completion(%(CONCAT("a", b)), inference_id: "llm", column: "the answer", timeout: "30s") => %(COMPLETION `the answer` = CONCAT("a", b) WITH {"inference_id": "llm", "timeout": "30s"}),
      base.mmr("vec", limit: 3) => "MMR ON vec LIMIT 3",
      base.mmr("vec", limit: 3, query_vector: [0.1, 0.2], lambda: 0.5) => %(MMR [0.1, 0.2] ON vec LIMIT 3 WITH {"lambda": 0.5}),
      base.mmr("vec", limit: 3, query_vector: "qv") => "MMR qv ON vec LIMIT 3",
    }.each { |query, command| query.to_s.should eq "FROM i\n| #{command}" }
  end

  it "rejects bad fuse, rerank and mmr arguments" do
    base = Q.from("i")
    expect_raises(ArgumentError) { base.fuse("max") }
    expect_raises(ArgumentError) { base.fuse(key_by: [] of String) }
    expect_raises(ArgumentError) { base.rerank("q", on: [] of String) }
    expect_raises(ArgumentError) { base.mmr("v", limit: -1) }
    expect_raises(ArgumentError) { base.mmr("v", limit: 1, lambda: 2) }
  end

  it "renders SET directives before the source command" do
    base = Q.from("i")
    base.limit(1).set(time_zone: "+05:00").to_s.should eq %(SET time_zone = "+05:00";\nFROM i\n| LIMIT 1)
    base.set(time_zone: %(a"; b), approximation: {"rows" => 10000}).limit(2).to_s.should eq(
      %(SET time_zone = "a\\"; b";\nSET approximation = {"rows": 10000};\nFROM i\n| LIMIT 2))
    base.set({"approximation" => true}).set({unmapped_fields: "load"}).to_s.should eq(
      %(SET approximation = true;\nSET unmapped_fields = "load";\nFROM i))
    base.to_s.should eq "FROM i"
  end

  it "rejects bad SET directives" do
    base = Q.from("i")
    expect_raises(ArgumentError) { base.set }
    expect_raises(ArgumentError) { base.set({} of String => String) }
    expect_raises(ArgumentError) { base.set({"a = 1; b" => 1}) }
    expect_raises(ArgumentError) { base.set(time_zone: nil) }
    expect_raises(ArgumentError) { Q.branch.set(time_zone: "UTC") }
  end

  it "renders highlight" do
    base = Q.from("i")
    functions = Elasticsearch::ESQL::Functions
    match = functions.match("title", %(say "hi"))
    {
      base.highlight => "HIGHLIGHT",
      base.highlight("fox") => %(HIGHLIGHT "fox"),
      base.highlight(%(a "quick" \\ fox), on: "title") => %(HIGHLIGHT "a \\"quick\\" \\\\ fox" ON title),
      base.highlight(match) => %(HIGHLIGHT "MATCH(title, \\"say \\\\\\"hi\\\\\\"\\")"),
      base.highlight(functions.expression(match), on: :title) => %(HIGHLIGHT MATCH(title, "say \\"hi\\"") ON title),
      base.highlight(on: ["title", "book body"]) => "HIGHLIGHT ON title, `book body`",
      base.highlight("fox", on: "*") => %(HIGHLIGHT "fox" ON *),
      base.highlight("fox", on: [:*]) => %(HIGHLIGHT "fox" ON *),
      base.highlight(prefix: "hl_") => %(HIGHLIGHT prefix = "hl_"),
      base.highlight("fox", on: "title", prefix: "") => %(HIGHLIGHT prefix = "" "fox" ON title),
      base.highlight("fox", with: {number_of_fragments: 0}) => %(HIGHLIGHT "fox" WITH {"number_of_fragments": 0}),
      base.highlight(on: "title", with: {"pre_tags" => [%(<b a="1">)]}) => %(HIGHLIGHT ON title WITH {"pre_tags": ["<b a=\\"1\\">"]}),
    }.each do |query, command|
      query.to_s.should eq "FROM i\n| #{command}"
    end
    expect_raises(ArgumentError, "highlight on: needs at least one column") { base.highlight("a", on: [] of String) }
    expect_raises(ArgumentError) { base.highlight("a", on: "") }
  end

  it "renders dense_vector" do
    base = Q.from("i")
    {
      base.dense_vector("title")                                => "DENSE_VECTOR title",
      base.dense_vector("title", :"book body")                  => "DENSE_VECTOR title, `book body`",
      base.dense_vector(["title", "body"])                      => "DENSE_VECTOR title, body",
      base.dense_vector("title", as: "title vector")            => "DENSE_VECTOR `title vector` = title",
      base.dense_vector(["title"], as: :v)                      => "DENSE_VECTOR v = title",
      base.dense_vector("title", "body", suffix: %(_"v"))       => %(DENSE_VECTOR suffix = "_\\"v\\"" ON title, body),
      base.dense_vector("img", inference_id: "e", type: :image) => %(DENSE_VECTOR img WITH {"inference_id": "e", "type": "image"}),
      base.dense_vector("title", as: "v", timeout: "30s")       => %(DENSE_VECTOR v = title WITH {"timeout": "30s"}),
    }.each do |query, command|
      query.to_s.should eq "FROM i\n| #{command}"
    end
  end

  it "renders limit by, dedup and ip_location" do
    base = Q.from("i")
    {
      base.limit(3)                                                                                                    => "LIMIT 3",
      base.limit(3, by: "host.name")                                                                                   => "LIMIT 3 BY host.name",
      base.limit(1, by: ["a", "BUCKET(n, 10)"])                                                                        => "LIMIT 1 BY a, BUCKET(n, 10)",
      base.limit(2, by: [] of String)                                                                                  => "LIMIT 2",
      base.dedup                                                                                                       => "DEDUP",
      base.ip_location("geo", "client_ip")                                                                             => "IP_LOCATION geo = client_ip",
      base.ip_location("client geo", "TO_IP(ip)")                                                                      => "IP_LOCATION `client geo` = TO_IP(ip)",
      base.ip_location(:g, "ip", first_only: false)                                                                    => %(IP_LOCATION g = ip WITH { "first_only": false }),
      base.ip_location("g", "ip", database_file: %(a"b.mmdb), properties: ["city_name", "location"], first_only: true) => %(IP_LOCATION g = ip WITH { "database_file": "a\\"b.mmdb", "properties": ["city_name", "location"], "first_only": true }),
    }.each do |query, command|
      query.to_s.should eq "FROM i\n| #{command}"
    end
  end

  it "rejects bad dense_vector arguments" do
    base = Q.from("i")
    expect_raises(ArgumentError, "one input column") { base.dense_vector("a", "b", as: "v") }
    expect_raises(ArgumentError, "not both") { base.dense_vector("a", as: "v", suffix: "_v") }
    expect_raises(ArgumentError, "at least one column") { base.dense_vector }
    expect_raises(ArgumentError, "at least one column") { base.dense_vector([] of String, suffix: "_v") }
    expect_raises(ArgumentError) { base.dense_vector("") }
  end

  it "rejects bad limit by and ip_location arguments" do
    base = Q.from("i")
    expect_raises(ArgumentError, "limit by: cannot be blank") { base.limit(1, by: " ") }
    expect_raises(ArgumentError) { base.limit(-1, by: "a") }
    expect_raises(ArgumentError) { base.ip_location("", "ip") }
    expect_raises(ArgumentError) { base.ip_location("g", "ip", properties: [] of String) }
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
      -> { query.inline_stats({} of String => String) }, -> { query.inline_stats("COUNT(*)", by: "") },
      -> { query.change_point("") }, -> { query.change_point("n", by: " ") },
      -> { query.sample(0.0) }, -> { query.sample(1.0) }, -> { query.sample(-0.1) },
      -> { query.sample(Float64::NAN) }, -> { query.user_agent("ua", "a", properties: [] of String) },
      -> { Q.ts("a,b") }, -> { Q.ts("i", metadata: [] of String) },
    ].each { |invalid| expect_raises(ArgumentError) { invalid.call } }
  end

  it "renders ts, metrics_info and ts_info" do
    Q.ts("metrics-*", "my index", metadata: ["_index"]).metrics_info.to_s.should eq(
      %(TS metrics-*, "my index" METADATA _index\n| METRICS_INFO))
    Q.ts("k8s").ts_info.to_s.should eq "TS k8s\n| TS_INFO"
  end

  it "renders inline_stats like stats" do
    query = Q.from("i")
    query.inline_stats("MAX(a)", "MIN(a)", by: ["b", "c"]).to_s.should eq "FROM i\n| INLINE STATS MAX(a), MIN(a) BY b, c"
    query.inline_stats({"max a" => "MAX(a)"}).to_s.should eq "FROM i\n| INLINE STATS `max a` = MAX(a)"
    query.inline_stats(total: "SUM(a)", by: "b").to_s.should eq "FROM i\n| INLINE STATS total = SUM(a) BY b"
    query.inline_stats({total: "SUM(a)"}).to_s.should eq "FROM i\n| INLINE STATS total = SUM(a)"
    expect_raises(ArgumentError, "inline_stats needs an aggregation") { query.inline_stats(by: "b") }
  end

  it "renders change_point and sample" do
    query = Q.from("i")
    query.change_point("n").to_s.should eq "FROM i\n| CHANGE_POINT n"
    query.change_point("bytes out", on: "@timestamp", as: {"the type", :p}, by: ["host", "region"]).to_s.should eq(
      "FROM i\n| CHANGE_POINT `bytes out` ON @timestamp AS `the type`, p BY host, region")
    query.sample(0.25).to_s.should eq "FROM i\n| SAMPLE 0.25"
    query.to_s.should eq "FROM i"
  end

  it "renders the parsing commands" do
    query = Q.from("i")
    query.uri_parts("my url", "url").to_s.should eq "FROM i\n| URI_PARTS `my url` = url"
    query.registered_domain("rd", "domain").to_s.should eq "FROM i\n| REGISTERED_DOMAIN rd = domain"
    query.user_agent("ua", "agent").to_s.should eq "FROM i\n| USER_AGENT ua = agent"
    query.user_agent("ua", "agent", regex_file: %(a"b.yml), extract_device_type: false, properties: ["name", "os"]).to_s.should eq(
      %(FROM i\n| USER_AGENT ua = agent WITH { "regex_file": "a\\"b.yml", "extract_device_type": false, "properties": ["name", "os"] }))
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
