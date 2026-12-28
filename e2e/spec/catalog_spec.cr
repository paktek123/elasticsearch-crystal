# End-to-end: needs a cluster. Run with `make e2e-test`.
require "spec"
require "../src/catalog"

ES_URL = ENV.fetch("ES_CRYSTAL_TEST_URL", "http://localhost:9250")

CLIENT = Elasticsearch::API::Client.new({:url => ES_URL})
INDEX  = "e2e-catalog"
COPY   = "e2e-catalog-v2"
ALIAS  = "e2e-catalog-live"
SHOP   = Catalog.new(CLIENT, INDEX)

BOOKS = {
  "1" => Book.new("The Crystal Shard", "Salvatore", "fantasy", 1988, 9.0, [0.9, 0.1, 0.0]),
  "2" => Book.new("The Left Hand of Darkness", "Le Guin", "scifi", 1969, 11.0, [0.1, 0.9, 0.0]),
  "3" => Book.new("A Wizard of Earthsea", "Le Guin", "fantasy", 1968, 7.0, [0.8, 0.2, 0.1]),
  "4" => Book.new("Dune", "Herbert", "scifi", 1965, 13.0, [0.0, 0.8, 0.2]),
  "5" => Book.new("Neuromancer", "Gibson", "scifi", 1984, 12.0, [0.1, 0.2, 0.9]),
}

alias Q = Catalog::Q
alias Search = Catalog::Search

def drop_indices
  [INDEX, COPY].each { |name| CLIENT.indices.delete({:index => name, :ignore => 404}) }
end

Spec.before_suite do
  CLIENT.cluster.health({:wait_for_status => "yellow", :timeout => "60s"})
  drop_indices
  SHOP.create
  SHOP.import(BOOKS)
end

Spec.after_suite { drop_indices }

describe "An application using elasticsearch-crystal" do
  it "connects and reads cluster information" do
    CLIENT.info.as(JSON::Any)["version"]["number"].as_s.should match(/^\d+\.\d+/)
    rows = CLIENT.cat.indices({:index => INDEX, :format => "json"}).as(JSON::Any)
    rows[0]["index"].as_s.should eq(INDEX)
  end

  it "imports documents in bulk" do
    CLIENT.count_as({:index => INDEX}).count.should eq(BOOKS.size)
  end

  it "creates, reads, updates and deletes a document" do
    SHOP.add("tmp", Book.new("Draft", "Nobody", "draft", 2000, 1.0))
    SHOP.find("tmp").try(&.title).should eq("Draft")
    expect_raises(Elasticsearch::ConflictError) { SHOP.add("tmp", BOOKS["1"]) }
    SHOP.reprice("tmp", 2.5)
    SHOP.find("tmp").try(&.price).should eq(2.5)
    SHOP.remove("tmp")
    SHOP.find("tmp").should be_nil
    CLIENT.exists({:index => INDEX, :id => "tmp"}).should be_false
  end

  it "searches with the query DSL" do
    search = Search.new.query(Q.match("title", "crystal wizard")).filter(Q.range("year", gte: 1980))
    SHOP.titles(search).should eq(["The Crystal Shard"])

    search = Search.new.query(Q.term("author", "Le Guin")).sort("year").size(1).from(1)
    SHOP.titles(search).should eq(["The Left Hand of Darkness"])
  end

  it "highlights matches" do
    hits = SHOP.search(Search.new.query(Q.match("title", "dune")).highlight("title"))
    hits.first.highlight.try(&.["title"]).should eq(["<em>Dune</em>"])
  end

  it "aggregates" do
    SHOP.genre_prices.should eq({"scifi" => 12.0, "fantasy" => 8.0})
  end

  it "runs a kNN search" do
    search = Search.new.knn("embedding", [0.1, 0.2, 0.9], k: 1, num_candidates: 10)
    SHOP.titles(search).should eq(["Neuromancer"])
  end

  it "runs several searches through the msearch helper" do
    msearch = Elasticsearch::Helpers::MSearch.new(CLIENT, index: INDEX, operations: 2)
    begin
      response = msearch.search({} of String => String, {"query" => {"term" => {"genre" => "scifi"}}})
      response["hits"]["total"]["value"].as_i.should eq(3)
    ensure
      msearch.close
    end
  end

  it "walks every document with point in time and scroll" do
    ids = [] of String
    Elasticsearch::Helpers.each_hit(CLIENT, INDEX, size: 2) { |hit| ids << hit["_id"].as_s }
    ids.sort.should eq(BOOKS.keys)

    ids.clear
    Elasticsearch::Helpers.scan(CLIENT, INDEX, size: 2) { |hit| ids << hit["_id"].as_s }
    ids.sort.should eq(BOOKS.keys)
  end

  it "queries with ES|QL" do
    query = "FROM #{INDEX} | SORT year | LIMIT 2 | KEEP title, year"
    records = CLIENT.esql.query_records({:body => {"query" => query}})[:records]
    records.map(&.["title"].as_s).should eq(["Dune", "A Wizard of Earthsea"])
  end

  it "reindexes behind an alias, keeping the vectors" do
    SHOP.publish(COPY, ALIAS).success_count.should eq(BOOKS.size)
    search = Search.new.knn("embedding", [0.1, 0.2, 0.9], k: 1, num_candidates: 10)
    SHOP.titles(search, ALIAS).should eq(["Neuromancer"])
  end

  it "reports API errors as typed exceptions" do
    error = expect_raises(Elasticsearch::BadRequestError) do
      CLIENT.search({:index => INDEX, :body => {"query" => {"no_such_query" => {} of String => String}}})
    end
    error.status.should eq(400)
    expect_raises(Elasticsearch::NotFoundError) { CLIENT.count({:index => "e2e-missing"}) }
  end

  it "reports an unreachable server" do
    offline = Elasticsearch::API::Client.new({:host => "localhost", :port => 1})
    expect_raises(Elasticsearch::ConnectionError) { offline.info }
  end
end
