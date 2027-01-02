require "../support/fake_transport"

private alias F = Elasticsearch::ESQL::Functions

describe Elasticsearch::ESQL::Functions do
  it "renders string functions" do
    {
      F.concat(F.field("title"), F.literal(" "), F.field("last name")) => %(CONCAT(title, " ", `last name`)),
      F.concat(F.field("a"), F.field("b"))                             => "CONCAT(a, b)",
      F.substring("name", 1)                                           => "SUBSTRING(name, 1)",
      F.substring("name", -3, 2)                                       => "SUBSTRING(name, -3, 2)",
      F.left("name", 3)                                                => "LEFT(name, 3)",
      F.right("name", F.expression(F.length("code")))                  => "RIGHT(name, LENGTH(code))",
      F.length(:name)                                                  => "LENGTH(name)",
      F.trim("name")                                                   => "TRIM(name)",
      F.ltrim("name")                                                  => "LTRIM(name)",
      F.rtrim("name")                                                  => "RTRIM(name)",
      F.to_lower("name")                                               => "TO_LOWER(name)",
      F.to_upper(F.literal("a"))                                       => %(TO_UPPER("a")),
      F.reverse("first name")                                          => "REVERSE(`first name`)",
      F.repeat("name", 2)                                              => "REPEAT(name, 2)",
      F.replace("name", %q(\s+"), "_")                                 => %q(REPLACE(name, "\\s+\"", "_")),
      F.split("tags", ";")                                             => %(SPLIT(tags, ";")),
      F.starts_with("first name", %(say "hi"))                         => %q(STARTS_WITH(`first name`, "say \"hi\"")),
      F.ends_with("name", F.field("suffix"))                           => "ENDS_WITH(name, suffix)",
      F.contains("name", "a")                                          => %(CONTAINS(name, "a")),
      F.locate("name", "a")                                            => %(LOCATE(name, "a")),
      F.locate("name", "a", 3)                                         => %(LOCATE(name, "a", 3)),
    }.each { |actual, expected| actual.should eq expected }
  end

  it "renders search functions" do
    F.match("title", "crystal").should eq %(MATCH(title, "crystal"))
    F.match(:year, 2024).should eq "MATCH(year, 2024)"
    F.match_phrase("title", "the crystal").should eq %(MATCH_PHRASE(title, "the crystal"))
    F.multi_match("crystal", "title", :body).should eq %(MULTI_MATCH("crystal", title, body))
    F.qstr("title: crystal").should eq %(QSTR("title: crystal"))
    F.kql("title: crystal").should eq %(KQL("title: crystal"))
    F.knn("vector", [0.5, 1.0]).should eq "KNN(vector, [0.5, 1.0])"
    F.score(F.match("title", "crystal")).should eq %(SCORE(MATCH(title, "crystal")))
  end

  it "renders options as an escaped map" do
    F.match("t", "x", {fuzziness: "AUTO", boost: 2.5}).should eq %(MATCH(t, "x", {"fuzziness": "AUTO", "boost": 2.5}))
    F.match_phrase("t", "x", {slop: 1}).should eq %(MATCH_PHRASE(t, "x", {"slop": 1}))
    F.multi_match("x", "a", options: {"type" => "phrase"}).should eq %(MULTI_MATCH("x", a, {"type": "phrase"}))
    F.qstr("x", {default_field: %(a"b)}).should eq %(QSTR("x", {"default_field": "a\\"b"}))
    F.kql("x", {case_insensitive: true}).should eq %(KQL("x", {"case_insensitive": true}))
    F.knn("v", [1], {k: 3}).should eq %(KNN(v, [1], {"k": 3}))
    F.match("t", "x", {} of String => String).should eq %(MATCH(t, "x"))
  end

  it "escapes values and field names" do
    F.match("first name", %(say "hi" \\ bye)).should eq %(MATCH(`first name`, "say \\"hi\\" \\\\ bye"))
    F.sum("a`b").should eq "SUM(`a``b`)"
    F.count("*").should eq "COUNT(`*`)"
  end

  it "renders aggregations" do
    F.count.should eq "COUNT(*)"
    F.count("n").should eq "COUNT(n)"
    F.count_distinct("n").should eq "COUNT_DISTINCT(n)"
    F.count_distinct("n", 3000).should eq "COUNT_DISTINCT(n, 3000)"
    {F.sum("n"), F.avg("n"), F.min("n"), F.max("n"), F.median("n"), F.values("n")}
      .should eq({"SUM(n)", "AVG(n)", "MIN(n)", "MAX(n)", "MEDIAN(n)", "VALUES(n)"})
    F.percentile("n", 95).should eq "PERCENTILE(n, 95)"
    F.percentile("n", 99.9).should eq "PERCENTILE(n, 99.9)"
  end

  it "renders grouping functions" do
    F.bucket("@timestamp", "1 month").should eq "BUCKET(@timestamp, 1 month)"
    F.bucket(:price, 10).should eq "BUCKET(price, 10)"
    F.bucket("price", 2.5).should eq "BUCKET(price, 2.5)"
    F.bucket("hired", 20, "1985-01-01", F.expression(F.now))
      .should eq %(BUCKET(hired, 20, "1985-01-01", NOW()))
    F.categorize("message").should eq "CATEGORIZE(message)"
    F.categorize("message", {output_format: "tokens"}).should eq %(CATEGORIZE(message, {"output_format": "tokens"}))
  end

  it "renders date functions" do
    F.date_trunc("2 weeks", "hired").should eq "DATE_TRUNC(2 weeks, hired)"
    F.date_diff("day", "hired", F.expression(F.now)).should eq %(DATE_DIFF("day", hired, NOW()))
    F.date_extract("year", "hired").should eq %(DATE_EXTRACT("year", hired))
    F.date_format("hired").should eq "DATE_FORMAT(hired)"
    F.date_format("hired", "yyyy").should eq %(DATE_FORMAT("yyyy", hired))
    F.date_parse("yyyy-MM-dd", "day").should eq %(DATE_PARSE("yyyy-MM-dd", day))
    F.date_parse("d MMM", F.literal("1 May"), {locale: "en"})
      .should eq %(DATE_PARSE("d MMM", "1 May", {"locale": "en"}))
    F.now.should eq "NOW()"
  end

  it "tells fields and values apart in conditionals" do
    F.coalesce(F.field("nick name"), F.field("name"), F.literal(%(say "hi")))
      .should eq %(COALESCE(`nick name`, name, "say \\"hi\\""))
    F.greatest(F.field("a"), 10, 2.5).should eq "GREATEST(a, 10, 2.5)"
    F.least(F.field("a"), F.expression(F.to_integer("b"))).should eq "LEAST(a, TO_INTEGER(b))"
  end

  it "renders conversions" do
    {F.to_string("n"), F.to_integer("n"), F.to_long("n"), F.to_double("n")}
      .should eq({"TO_STRING(n)", "TO_INTEGER(n)", "TO_LONG(n)", "TO_DOUBLE(n)"})
    {F.to_boolean("n"), F.to_datetime("n"), F.to_ip("n")}.should eq({"TO_BOOLEAN(n)", "TO_DATETIME(n)", "TO_IP(n)"})
    F.to_ip("n", {leading_zeros: "octal"}).should eq %(TO_IP(n, {"leading_zeros": "octal"}))
    F.to_datetime(F.literal("2024-01-01")).should eq %(TO_DATETIME("2024-01-01"))
    F.to_string("first name").should eq "TO_STRING(`first name`)"
  end

  it "renders the newer aggregations" do
    F.std_dev("n").should eq "STD_DEV(n)"
    F.top("n", 3).should eq %(TOP(n, 3, "asc"))
    F.top("n", 3, :DESC).should eq %(TOP(n, 3, "desc"))
    F.weighted_avg("n", "w").should eq "WEIGHTED_AVG(n, w)"
    expect_raises(ArgumentError) { F.top("n", 3, "up") }
  end

  it "renders multivalue functions" do
    {
      F.mv_avg("n")                                  => "MV_AVG(n)",
      F.mv_count(:n)                                 => "MV_COUNT(n)",
      F.mv_dedupe("first name")                      => "MV_DEDUPE(`first name`)",
      F.mv_first(F.expression(F.split("tags", ";"))) => %(MV_FIRST(SPLIT(tags, ";"))),
      F.mv_last("n")                                 => "MV_LAST(n)",
      F.mv_max("n")                                  => "MV_MAX(n)",
      F.mv_median("n")                               => "MV_MEDIAN(n)",
      F.mv_median_absolute_deviation("n")            => "MV_MEDIAN_ABSOLUTE_DEVIATION(n)",
      F.mv_min("n")                                  => "MV_MIN(n)",
      F.mv_sum("n")                                  => "MV_SUM(n)",
      F.mv_concat("tags", %( "x" ))                  => %q(MV_CONCAT(tags, " \"x\" ")),
      F.mv_percentile("n", 95)                       => "MV_PERCENTILE(n, 95)",
      F.mv_percentile("n", 99.9)                     => "MV_PERCENTILE(n, 99.9)",
      F.mv_slice("n", 1)                             => "MV_SLICE(n, 1)",
      F.mv_slice("n", -3, -1)                        => "MV_SLICE(n, -3, -1)",
      F.mv_sort("n", :asc)                           => %(MV_SORT(n, "asc")),
      F.mv_sort("n", "DESC")                         => %(MV_SORT(n, "desc")),
      F.mv_zip("a", "b")                             => "MV_ZIP(a, b)",
      F.mv_zip("a", "b", ":")                        => %(MV_ZIP(a, b, ":")),
      F.mv_append("a", F.literal("x"))               => %(MV_APPEND(a, "x")),
      F.mv_contains("a", "b")                        => "MV_CONTAINS(a, b)",
      F.mv_intersects("a", "b")                      => "MV_INTERSECTS(a, b)",
      F.mv_intersection("a", "b")                    => "MV_INTERSECTION(a, b)",
      F.mv_union("a", "b")                           => "MV_UNION(a, b)",
      F.mv_difference("a", "b")                      => "MV_DIFFERENCE(a, b)",
    }.each { |actual, expected| actual.should eq expected }
    expect_raises(ArgumentError, "mv_sort order must be asc or desc") { F.mv_sort("n", "up") }
  end

  it "renders aggregations of expressions" do
    rate = F.expression(F.rate("requests"))
    {F.count(rate), F.count_distinct(rate, 10), F.sum(rate), F.avg(rate)}.should eq(
      {"COUNT(RATE(requests))", "COUNT_DISTINCT(RATE(requests), 10)", "SUM(RATE(requests))", "AVG(RATE(requests))"})
    {F.min(rate), F.max(rate), F.median(rate), F.values(rate), F.percentile(rate, 95)}.should eq(
      {"MIN(RATE(requests))", "MAX(RATE(requests))", "MEDIAN(RATE(requests))", "VALUES(RATE(requests))",
       "PERCENTILE(RATE(requests), 95)"})
  end

  it "renders vector similarity functions" do
    {
      F.v_cosine("embedding", [0.5, -1.0, 2.0])              => "V_COSINE(embedding, [0.5, -1.0, 2.0])",
      F.v_dot_product([1, 2], :embedding)                    => "V_DOT_PRODUCT([1, 2], embedding)",
      F.v_hamming("byte vector", [0, 127])                   => "V_HAMMING(`byte vector`, [0, 127])",
      F.v_l1_norm("a", "b")                                  => "V_L1_NORM(a, b)",
      F.v_l2_norm("a", F.expression(F.to_dense_vector("b"))) => "V_L2_NORM(a, TO_DENSE_VECTOR(b))",
      F.v_magnitude("embedding")                             => "V_MAGNITUDE(embedding)",
      F.v_magnitude([3, 4])                                  => "V_MAGNITUDE([3, 4])",
    }.each { |actual, expected| actual.should eq expected }
  end

  it "renders embedding, chunk and snippet functions" do
    F.to_dense_vector("raw vector").should eq "TO_DENSE_VECTOR(`raw vector`)"
    F.text_embedding(%(say "hi"), "my-model").should eq %q(TEXT_EMBEDDING("say \"hi\"", "my-model"))
    F.text_embedding(F.expression("?text"), "my-model").should eq %(TEXT_EMBEDDING(?text, "my-model"))
    F.chunk("body").should eq "CHUNK(body)"
    F.chunk("body", {strategy: "word", max_chunk_size: 10, overlap: 1})
      .should eq %(CHUNK(body, {"strategy": "word", "max_chunk_size": 10, "overlap": 1}))
    F.chunk("body", {"strategy" => "recursive", "max_chunk_size" => 100, "separators" => ["##"]})
      .should eq %(CHUNK(body, {"strategy": "recursive", "max_chunk_size": 100, "separators": ["##"]}))
    F.top_snippets("body", %(a "quoted" word)).should eq %q(TOP_SNIPPETS(body, "a \"quoted\" word"))
    F.top_snippets(F.expression(F.chunk("body")), F.expression("?question"), {num_snippets: 3})
      .should eq %(TOP_SNIPPETS(CHUNK(body), ?question, {"num_snippets": 3}))
  end

  it "renders time series aggregations" do
    {F.rate("n"), F.irate("n"), F.increase("n"), F.delta("n"), F.idelta("n"), F.deriv("n")}
      .should eq({"RATE(n)", "IRATE(n)", "INCREASE(n)", "DELTA(n)", "IDELTA(n)", "DERIV(n)"})
    {F.avg_over_time("n"), F.min_over_time("n"), F.max_over_time("n"), F.sum_over_time("n")}
      .should eq({"AVG_OVER_TIME(n)", "MIN_OVER_TIME(n)", "MAX_OVER_TIME(n)", "SUM_OVER_TIME(n)"})
    {F.count_over_time("n"), F.first_over_time("n"), F.last_over_time("n"), F.stddev_over_time("n")}
      .should eq({"COUNT_OVER_TIME(n)", "FIRST_OVER_TIME(n)", "LAST_OVER_TIME(n)", "STDDEV_OVER_TIME(n)"})
    {F.variance_over_time("n"), F.present_over_time("n"), F.absent_over_time("n")}
      .should eq({"VARIANCE_OVER_TIME(n)", "PRESENT_OVER_TIME(n)", "ABSENT_OVER_TIME(n)"})
    F.count_distinct_over_time("n").should eq "COUNT_DISTINCT_OVER_TIME(n)"
    F.count_distinct_over_time("n", 3000).should eq "COUNT_DISTINCT_OVER_TIME(n, 3000)"
    F.percentile_over_time(:n, 99.9).should eq "PERCENTILE_OVER_TIME(n, 99.9)"
    F.sum(F.expression(F.rate("requests"))).should eq "SUM(RATE(requests))"
  end

  it "renders windows" do
    {F.rate("n", "10 minutes"), F.irate("n", "1 m"), F.increase("n", "1 hour"), F.delta("n", "1 hour")}
      .should eq({"RATE(n, 10 minutes)", "IRATE(n, 1 m)", "INCREASE(n, 1 hour)", "DELTA(n, 1 hour)"})
    {F.idelta("n", "1 hour"), F.deriv("n", "1 hour"), F.avg_over_time("n", "1 hour"), F.min_over_time("n", "1 hour")}
      .should eq({"IDELTA(n, 1 hour)", "DERIV(n, 1 hour)", "AVG_OVER_TIME(n, 1 hour)", "MIN_OVER_TIME(n, 1 hour)"})
    {F.max_over_time("n", "1 day"), F.sum_over_time("n", "1 day"), F.count_over_time("n", "1 day")}
      .should eq({"MAX_OVER_TIME(n, 1 day)", "SUM_OVER_TIME(n, 1 day)", "COUNT_OVER_TIME(n, 1 day)"})
    {F.first_over_time("n", "1 day"), F.last_over_time("n", "1 day"), F.stddev_over_time("n", "1 day")}
      .should eq({"FIRST_OVER_TIME(n, 1 day)", "LAST_OVER_TIME(n, 1 day)", "STDDEV_OVER_TIME(n, 1 day)"})
    {F.variance_over_time("n", "1 day"), F.present_over_time("n", "1 day"), F.absent_over_time("n", "1 day")}
      .should eq({"VARIANCE_OVER_TIME(n, 1 day)", "PRESENT_OVER_TIME(n, 1 day)", "ABSENT_OVER_TIME(n, 1 day)"})
    expect_raises(ArgumentError) { F.rate("n", "10m) | DROP n") }
    expect_raises(ArgumentError) { F.avg_over_time("n", "soon") }
  end

  it "renders tbucket and trange" do
    F.tbucket("1 hour").should eq "TBUCKET(1 hour)"
    F.tbucket(20).should eq "TBUCKET(20)"
    F.tbucket(3, "2024-01-01T00:00:00Z", F.expression(F.now))
      .should eq %(TBUCKET(3, "2024-01-01T00:00:00Z", NOW()))
    F.trange("1 hour").should eq "TRANGE(1 hour)"
    F.trange("2024-01-01T00:00:00Z", "2024-01-02T00:00:00Z")
      .should eq %(TRANGE("2024-01-01T00:00:00Z", "2024-01-02T00:00:00Z"))
    F.trange(1715300236000, F.expression(F.now)).should eq "TRANGE(1715300236000, NOW())"
    expect_raises(ArgumentError) { F.tbucket("hourly") }
    expect_raises(ArgumentError) { F.trange("1 hour) | DROP n") }
  end

  it "validates time spans" do
    F.date_trunc("1 MONTH", "d").should eq "DATE_TRUNC(1 MONTH, d)"
    F.date_trunc("15 min", "d").should eq "DATE_TRUNC(15 min, d)"
    ["", "month", "1month", "0 days", "-1 day", "1.5 hours", "1 fortnight", "1 day)", "1 day\n", "1 day, d) | DROP x"].each do |span|
      expect_raises(ArgumentError, "Invalid time span") { F.date_trunc(span, "d") }
      expect_raises(ArgumentError, "Invalid time span") { F.bucket("d", span) }
    end
  end

  it "works in query commands" do
    query = Elasticsearch::ESQL.from("books").where(F.match("title", "x")).stats(total: F.count, by: "author")
    query.to_s.should eq %(FROM books\n| WHERE MATCH(title, "x")\n| STATS total = COUNT(*) BY author)
  end
end
