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
  else
    pending "the ES|QL builder specs need ES >= 8.19"
  end
end
