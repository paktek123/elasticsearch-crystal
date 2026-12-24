require "../../spec_helper"

private def open_contexts : Int64
  response = Elasticsearch::Test.request("GET", "search_helper_test/_stats/search")
  JSON.parse(response.body)["_all"]["total"]["search"]["open_contexts"].as_i64
end

describe "Elasticsearch::Helpers.each_hit and scan" do
  it "iterate over 2500 documents and release the search context" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "search_helper_test", :ignore => 404})
    begin
      client.indices.create({:index => "search_helper_test", :body => {"settings" => {"number_of_shards" => 3}}})
      actions = (0...2500).map do |i|
        Elasticsearch::Helpers::BulkAction.new("index", id: i.to_s, source: {"n" => i})
      end
      Elasticsearch::Helpers::BulkIndexer.new(client, index: "search_helper_test", refresh: "true").run(actions)

      ids = [] of String
      Elasticsearch::Helpers.each_hit(client, index: "search_helper_test", size: 1000) { |hit| ids << hit["_id"].as_s }
      ids.size.should eq 2500
      ids.uniq.size.should eq 2500
      open_contexts.should eq 0

      scanned = [] of String
      Elasticsearch::Helpers.scan(client, index: "search_helper_test", size: 1000) { |hit| scanned << hit["_id"].as_s }
      scanned.size.should eq 2500
      scanned.uniq.size.should eq 2500
      open_contexts.should eq 0
    ensure
      client.indices.delete({:index => "search_helper_test", :ignore => 404})
    end
  end
end
