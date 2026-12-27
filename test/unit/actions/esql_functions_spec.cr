require "../support/fake_transport"

private alias F = Elasticsearch::ESQL::Functions

describe Elasticsearch::ESQL::Functions do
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

  it "works in query commands" do
    query = Elasticsearch::ESQL.from("books").where(F.match("title", "x")).stats(total: F.count, by: "author")
    query.to_s.should eq %(FROM books\n| WHERE MATCH(title, "x")\n| STATS total = COUNT(*) BY author)
  end
end
