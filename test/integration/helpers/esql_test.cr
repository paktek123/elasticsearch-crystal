require "../../spec_helper"

private struct EsqlHelperRow
  include JSON::Serializable

  getter a : Int64

  @[JSON::Field(key: "b")]
  getter total : Int64
end

describe Elasticsearch::Helpers::ESQL do
  it "returns records for both layouts" do
    skip_unless_es(">= 8.11")
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "esql_helper_test", :ignore => 404})
    begin
      client.indices.create({:index => "esql_helper_test"})
      client.index({:index => "esql_helper_test", :type => "_doc", :id => "1", :body => {"a" => 1, "b" => 10}})
      client.index({:index => "esql_helper_test", :type => "_doc", :id => "2", :body => {"a" => 2, "b" => 20}})
      client.indices.refresh({:index => "esql_helper_test"})
      query = "FROM esql_helper_test | KEEP a, b | SORT a"
      expected = JSON.parse(%([{"a":1,"b":10},{"a":2,"b":20}])).as_a.map(&.as_h)

      result = client.esql.query_records({:body => {"query" => query}})
      result[:columns].map(&.["name"].as_s).should eq ["a", "b"]
      result[:records].should eq expected

      client.esql.query_records({:body => {"query" => query, "columnar" => true}})[:records].should eq expected

      [false, true].each do |columnar|
        rows = client.esql.query_records_as(EsqlHelperRow, {:body => {"query" => query, "columnar" => columnar}})
        rows.map { |row| {row.a, row.total} }.should eq [{1, 10}, {2, 20}]
      end
    ensure
      client.indices.delete({:index => "esql_helper_test", :ignore => 404})
    end
  end

  it "runs an async query to completion" do
    skip_unless_es(">= 8.13")
    client = Elasticsearch::Test.client
    arguments = {:wait_for_completion_timeout => "0s", :body => {"query" => "ROW a = 1"}}

    response = Elasticsearch::Helpers::ESQL.async_query(client, arguments, timeout: 30.seconds)

    response["is_running"].as_bool.should be_false
    Elasticsearch::Helpers::ESQL.to_records(response)[:records].first["a"].should eq 1
  end
end
