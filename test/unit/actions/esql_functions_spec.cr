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
