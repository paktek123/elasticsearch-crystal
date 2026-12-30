require "../../spec_helper"
require "../../support_prometheus"

describe "ES|QL query builder" do
  client = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  if Elasticsearch::Test.es_version_at_least?(client, 8, 19)
    it "runs a built query with params" do
      client.indices.create({:index => "esql_builder_test"})
      {"a" => 1, "b" => 2, "c" => 3}.each do |name, n|
        client.index({:index => "esql_builder_test", :id => name, :body => {"first name" => name, "n" => n}})
      end
      client.indices.refresh({:index => "esql_builder_test"})

      query = Elasticsearch::ESQL.from("esql_builder_test").where("n > ?")
        .eval(label: %("say \\"hi\\""))
        .sort("first name DESC").keep("first name", "label").limit(5)
      response = client.esql.query({:query => query, :body => {"params" => [1]}}).as(JSON::Any)

      response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["first name", "label"]
      response["values"].as_a.map { |row| row[0].as_s }.should eq ["c", "b"]
    end

    it "matches with options and aggregates" do
      functions = Elasticsearch::ESQL::Functions
      client.indices.delete({:index => "esql_functions_test", :ignore => 404})
      client.indices.create({:index => "esql_functions_test", :body => {
        "mappings" => {"properties" => {"book title" => {"type" => "text"}, "price" => {"type" => "integer"}}},
      }})
      {"crystal guide" => 10, "crystal cookbook" => 30, "ruby guide" => 50}.each do |title, price|
        client.index({:index => "esql_functions_test", :id => title, :body => {"book title" => title, "price" => price}})
      end
      client.indices.refresh({:index => "esql_functions_test"})

      query = Elasticsearch::ESQL.from("esql_functions_test")
        .where(functions.match("book title", "cristal", {fuzziness: "AUTO"}))
        .stats(total: functions.count, price: functions.avg("price"))
      response = client.esql.query({:query => query}).as(JSON::Any)

      response["values"][0][0].as_i.should eq 2
      response["values"][0][1].as_f.should eq 20.0
      client.indices.delete({:index => "esql_functions_test"})
    end

    it "backticks column names containing reserved words" do
      query = Elasticsearch::ESQL.row({"source.as.number" => 1})
        .rename({"source.as.number" => "asn"}).eval({"where" => "asn"}).sort("where")
      response = client.esql.query({:query => query}).as(JSON::Any)
      response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["asn", "where"]
    end

    it "escapes row and dissect strings" do
      value = %(x" | \\ y)
      query = Elasticsearch::ESQL.row(a: value).dissect("a", "%{b}")
      response = client.esql.query({:query => query}).as(JSON::Any)
      response["values"][0].as_a.map(&.as_s).should eq [value, value]
    end

    # SAMPLE is in 8.19 and from 9.1 on, but not in 9.0.
    if Elasticsearch::Test.es_version_at_least?(client, 9, 1) || !Elasticsearch::Test.es_version_at_least?(client, 9, 0)
      it "samples rows" do
        query = Elasticsearch::ESQL.row(a: [1, 2, 3]).mv_expand("a").sample(0.5)
        response = client.esql.query({:query => query}).as(JSON::Any)
        response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["a"]
        response["values"].as_a.size.should be <= 3
      end
    else
      pending "SAMPLE needs ES 8.19 or >= 9.1"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 2)
      it "appends inline_stats columns to every row" do
        query = Elasticsearch::ESQL.row(a: [1, 2, 3]).mv_expand("a")
          .inline_stats({"the max" => "MAX(a)"}).sort("a")
        response = client.esql.query({:query => query}).as(JSON::Any)
        response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["a", "the max"]
        response["values"].as_a.map { |row| row.as_a.map(&.as_i) }.should eq [[1, 3], [2, 3], [3, 3]]
      end
    else
      pending "INLINE STATS needs ES >= 9.2"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 2)
      it "runs a hybrid query with fork and fuse" do
        client.indices.delete({:index => "esql_fork_test", :ignore => 404})
        client.indices.create({:index => "esql_fork_test", :body => {
          "mappings" => {"properties" => {"title" => {"type" => "text"}, "body" => {"type" => "text"}}},
        }})
        {"1" => {"crystal", "language"}, "2" => {"ruby", "crystal"}, "3" => {"go", "gopher"}}.each do |id, doc|
          client.index({:index => "esql_fork_test", :id => id, :body => {"title" => doc[0], "body" => doc[1]}})
        end
        client.indices.refresh({:index => "esql_fork_test"})

        esql = Elasticsearch::ESQL
        functions = Elasticsearch::ESQL::Functions
        query = esql.from("esql_fork_test", metadata: ["_id", "_index", "_score"])
          .fork(
            esql.branch.where(functions.match("title", "crystal")).sort("_score DESC").limit(10),
            esql.branch.where(functions.match("body", "crystal")).sort("_score DESC").limit(10))
          .fuse(:rrf, with: {rank_constant: 20}).sort("_score DESC").keep("title").limit(5)
        # FUSE needs a paid or trial license; CI runs on a basic one.
        begin
          response = client.esql.query({:query => query}).as(JSON::Any)
          response["values"].as_a.map { |row| row[0].as_s }.sort.should eq ["crystal", "ruby"]
        rescue ex : Elasticsearch::ApiError
          ex.message.to_s.downcase.should contain("license")
        end
        client.indices.delete({:index => "esql_fork_test"})
      end
    else
      pending "FORK and FUSE need ES >= 9.2"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 4)
      it "applies a SET time_zone directive" do
        query = Elasticsearch::ESQL.row(d: "2020-02-28T23:00:00.000Z")
          .eval(hour: %(DATE_EXTRACT("hour_of_day", d::datetime))).keep("hour")
          .set(time_zone: "+07:00")
        response = client.esql.query({:query => query}).as(JSON::Any)
        response["values"][0][0].as_i.should eq 6
      end
    else
      pending "SET needs ES >= 9.4"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 5)
      it "runs PROMQL instant and collapsed range queries" do
        Elasticsearch::Test.with_prometheus_metric(client) do |stream, at|
          instant = Elasticsearch::ESQL.promql("sum(cpu_usage)", name: "cpu.total", index: stream, time: at)
          response = client.esql.query({:query => instant}).as(JSON::Any)
          response["columns"].as_a.map { |c| c["name"].as_s }.should eq ["cpu.total", "step"]
          response["values"][0][0].as_f.should eq 0.5

          finish = Time.parse_rfc3339(at)
          range = Elasticsearch::ESQL.promql("sum by (host) (cpu_usage)", name: "cpu", index: [stream],
            start: finish - 5.minutes, end: finish, step: "1m", scrape_interval: 60).ts_collapse
          response = client.esql.query({:query => range}).as(JSON::Any)
          response["columns"].as_a.map { |c| c["name"].as_s }.sort.should eq ["cpu", "host", "step"]
          response["values"].as_a.size.should eq 1
        end
      end
    else
      pending "PROMQL time: and TS_COLLAPSE need ES >= 9.5"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 6)
      it "highlights matching text" do
        client.indices.delete({:index => "esql_highlight_test", :ignore => 404})
        client.indices.create({:index => "esql_highlight_test", :body => {
          "mappings" => {"properties" => {"title" => {"type" => "text"}}},
        }})
        client.index({:index => "esql_highlight_test", :id => "1", :body => {"title" => "crystal guide"}})
        client.indices.refresh({:index => "esql_highlight_test"})

        functions = Elasticsearch::ESQL::Functions
        match = functions.match("title", "crystal")
        base = Elasticsearch::ESQL.from("esql_highlight_test")
        {
          base.highlight(%("crystal"), on: "title")                                          => "highlight_title",
          base.highlight(functions.expression(match), on: "title", prefix: "hl_")            => "hl_title",
          base.where(match).highlight(on: "*", with: {pre_tags: "<em>", post_tags: "</em>"}) => "highlight_title",
        }.each do |query, column|
          response = client.esql.query({:query => query.keep(column)}).as(JSON::Any)
          response["values"][0][0].as_s.should eq "<em>crystal</em> guide"
        end
        client.indices.delete({:index => "esql_highlight_test"})
      end
    else
      pending "HIGHLIGHT needs ES >= 9.6"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 4)
      it "limits rows per group" do
        query = Elasticsearch::ESQL.row(a: [1, 2, 3, 4]).mv_expand("a").eval(b: "a % 2")
          .sort("a").limit(1, by: "b").sort("a")
        response = client.esql.query({:query => query}).as(JSON::Any)
        response["values"].as_a.map { |row| row.as_a.map(&.as_i) }.should eq [[1, 1], [2, 0]]
      end
    else
      pending "LIMIT BY needs ES >= 9.4"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 6)
      it "removes duplicate rows" do
        query = Elasticsearch::ESQL.row(a: [1, 2, 1]).mv_expand("a").dedup.sort("a")
        response = client.esql.query({:query => query}).as(JSON::Any)
        response["values"].as_a.map { |row| row[0].as_i }.should eq [1, 2]
      end
    else
      pending "DEDUP needs ES >= 9.6"
    end
  else
    pending "the ES|QL builder specs need ES >= 8.19"
  end
end
