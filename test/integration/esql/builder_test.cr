require "../../spec_helper"

describe "ES|QL query builder" do
  client = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

  if Elasticsearch::Test.es_version_at_least?(client, 8, 19)
    it "runs a built query with params" do
      client.indices.create({:index => "esql_builder_test"})
      {"a" => 1, "b" => 2, "c" => 3}.each do |name, n|
        client.index({:index => "esql_builder_test", :type => "_doc", :id => name, :body => {"first name" => name, "n" => n}})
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
        client.index({:index => "esql_functions_test", :type => "_doc", :id => title, :body => {"book title" => title, "price" => price}})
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
  else
    pending "the ES|QL builder specs need ES >= 8.19"
  end
end
