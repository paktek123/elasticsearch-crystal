require "../../spec_helper"

private alias F = Elasticsearch::ESQL::Functions

describe "ES|QL functions" do
  client = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  if Elasticsearch::Test.es_version_at_least?(client, 8, 19)
    it "groups stats by date_trunc and bucket" do
      index = "esql_grouping_test"
      client.indices.delete({:index => index, :ignore => 404})
      client.indices.create({:index => index, :body => {
        "mappings" => {"properties" => {"hired on" => {"type" => "date"}, "salary" => {"type" => "integer"}}},
      }})
      {"2024-01-05" => 10, "2024-01-20" => 30, "2024-02-10" => 50}.each do |date, salary|
        client.index({:index => index, :id => date, :body => {"hired on" => date, "salary" => salary}})
      end
      client.indices.refresh({:index => index})

      {F.date_trunc("1 month", "hired on"), F.bucket("hired on", "1 month")}.each do |month|
        query = Elasticsearch::ESQL.from(index)
          .stats(total: F.count, spread: F.std_dev("salary"), top: F.top("salary", 1, :desc),
            mean: F.weighted_avg("salary", "salary"), by: "month = #{month}")
          .sort("month").keep("total", "spread", "top", "mean", "month")
        rows = client.esql.query({:query => query}).as(JSON::Any)["values"].as_a

        rows.map { |row| row[0].as_i }.should eq [2, 1]
        rows.map { |row| row[1].as_f }.should eq [10.0, 0.0]
        rows.map { |row| row[2].as_i }.should eq [30, 50]
        rows.map { |row| row[3].as_f }.should eq [25.0, 50.0]
        rows.map { |row| row[4].as_s }.should eq ["2024-01-01T00:00:00.000Z", "2024-02-01T00:00:00.000Z"]
      end
      client.indices.delete({:index => index})
    end

    it "runs the date, conditional and conversion functions" do
      start = F.expression(F.to_datetime(F.literal("2024-03-15T10:00:00.000Z")))
      query = Elasticsearch::ESQL.row(day: "2024-03-01", n: "7")
        .eval({
          "parsed"  => F.date_parse("yyyy-MM-dd", "day"),
          "diff"    => F.date_diff("day", F.expression(F.date_parse("yyyy-MM-dd", "day")), start),
          "year"    => F.date_extract("year", start),
          "month"   => F.date_format(start, "yyyy-MM"),
          "recent"  => "#{F.now} > #{F.to_datetime("day")}",
          "first"   => F.coalesce(F.field("day"), F.literal("none")),
          "high"    => F.greatest(F.expression(F.to_integer("n")), 3),
          "low"     => F.least(F.expression(F.to_long("n")), F.expression(F.to_long(F.literal(3)))),
          "double"  => F.to_double("n"),
          "text"    => F.to_string(F.literal(5)),
          "boolean" => F.to_boolean(F.literal("TRUE")),
          "ip"      => F.to_ip(F.literal("10.0.0.1")),
        })
        .keep("diff", "year", "month", "recent", "first", "high", "low", "double", "text", "boolean", "ip")
      row = client.esql.query({:query => query}).as(JSON::Any)["values"][0]

      row.should eq JSON.parse(%([14, 2024, "2024-03", true, "2024-03-01", 7, 3, 7.0, "5", true, "10.0.0.1"]))
    end

    it "runs the multivalue functions" do
      query = Elasticsearch::ESQL.row(n: [3, 1, 2, 2])
        .eval({
          "total"  => F.mv_sum("n"),
          "size"   => F.mv_count("n"),
          "unique" => F.mv_count(F.expression(F.mv_dedupe("n"))),
          "sorted" => F.mv_sort("n", :desc),
          "part"   => F.mv_slice("n", 0, 1),
          "joined" => F.mv_concat(F.expression(F.to_string("n")), "-"),
        })
        .keep("total", "size", "unique", "sorted", "part", "joined")
      row = client.esql.query({:query => query}).as(JSON::Any)["values"][0]

      row.should eq JSON.parse(%([8, 4, 3, [3, 2, 2, 1], [3, 1], "3-1-2-2"]))
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 4)
      it "sums rates of a time series index by tbucket" do
        index = "esql_time_series_test"
        client.indices.delete({:index => index, :ignore => 404})
        client.indices.create({:index => index, :body => {
          "settings" => {
            "index.mode" => "time_series", "index.routing_path" => ["host"],
            "index.time_series.start_time" => "2023-12-31T00:00:00Z",
            "index.time_series.end_time" => "2024-01-02T00:00:00Z",
          },
          "mappings" => {"properties" => {
            "@timestamp" => {"type" => "date"},
            "host"       => {"type" => "keyword", "time_series_dimension" => true},
            "requests"   => {"type" => "long", "time_series_metric" => "counter"},
          }},
        }})
        {"a", "b"}.each do |host|
          {"00:00", "00:20", "00:40", "01:00", "01:20", "01:40"}.each_with_index do |time, n|
            client.index({:index => index, :body => {"@timestamp" => "2024-01-01T#{time}:00Z", "host" => host, "requests" => n * 1200}})
          end
        end
        client.indices.refresh({:index => index})

        query = Elasticsearch::ESQL.ts(index)
          .where(F.trange("2023-12-31T23:00:00Z", "2024-01-01T03:00:00Z"))
          .stats(total: F.sum(F.expression(F.rate("requests"))), by: "bucket = #{F.tbucket("1 hour")}")
          .sort("bucket").keep("total", "bucket")
        rows = client.esql.query({:query => query}).as(JSON::Any)["values"].as_a

        rows.map { |row| row[1].as_s }.should eq ["2024-01-01T00:00:00.000Z", "2024-01-01T01:00:00.000Z"]
        # Each host adds 1 request a second; the exact rate depends on extrapolation.
        rows.each { |row| row[0].as_f.should be > 0 }
        client.indices.delete({:index => index})
      end
    else
      pending "the ES|QL time series spec needs ES >= 9.4"
    end

    it "runs the string functions" do
      name = F.field("name")
      query = Elasticsearch::ESQL.row(name: "a;b;c", padded: "  x  ")
        .eval({
          "joined"   => F.concat(name, F.literal(%( "d"))),
          "part"     => F.substring("name", 3, 1),
          "ends"     => F.concat(F.expression(F.left("name", 1)), F.expression(F.right("name", 1))),
          "size"     => F.length("name"),
          "trimmed"  => F.trim("padded"),
          "upper"    => F.to_upper("name"),
          "reversed" => F.reverse("name"),
          "twice"    => F.repeat("name", 2),
          "replaced" => F.replace(F.literal("a1.b"), %q(\d\.), "-"),
          "parts"    => F.split("name", ";"),
          "starts"   => F.starts_with("name", "a;"),
          "position" => F.locate("name", ";", 3),
        })
        .keep("joined", "part", "ends", "size", "trimmed", "upper", "reversed", "twice", "replaced",
          "parts", "starts", "position")
      row = client.esql.query({:query => query}).as(JSON::Any)["values"][0]

      row.should eq JSON.parse(%(["a;b;c \\"d\\"", "b", "ac", 5, "x", "A;B;C", "c;b;a", "a;b;ca;b;c", "a-b",
        ["a", "b", "c"], true, 4]))
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 4)
      it "sorts by v_cosine" do
        index = "esql_vector_test"
        client.indices.delete({:index => index, :ignore => 404})
        client.indices.create({:index => index, :body => {
          "mappings" => {"properties" => {
            "title"     => {"type" => "keyword"},
            "embedding" => {"type" => "dense_vector", "dims" => 3},
          }},
        }})
        {"far" => [0.0, 0.0, 1.0], "exact" => [1.0, 0.0, 0.0], "near" => [1.0, 1.0, 0.0]}.each do |title, embedding|
          client.index({:index => index, :id => title, :body => {"title" => title, "embedding" => embedding}})
        end
        client.indices.refresh({:index => index})

        query = Elasticsearch::ESQL.from(index)
          .eval(similarity: F.v_cosine("embedding", [1.0, 0.0, 0.0]))
          .sort("similarity desc").keep("title", "similarity")
        rows = client.esql.query({:query => query}).as(JSON::Any)["values"].as_a

        rows.map { |row| row[0].as_s }.should eq ["exact", "near", "far"]
        client.indices.delete({:index => index})
      end
    else
      pending "the ES|QL vector function spec needs ES >= 9.4"
    end

    if Elasticsearch::Test.es_version_at_least?(client, 9, 2)
      it "runs contains" do
        query = Elasticsearch::ESQL.row(name: "crystal").eval(found: F.contains("name", "yst")).keep("found")
        client.esql.query({:query => query}).as(JSON::Any)["values"][0][0].as_bool.should be_true
      end
    else
      pending "CONTAINS needs ES >= 9.2"
    end
  else
    pending "the ES|QL function specs need ES >= 8.19"
  end
end
