require "../../spec_helper"

describe Elasticsearch::Helpers::BulkIndexer do
  it "indexes 1200 documents" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "bulk_helper_test", :ignore => 404})
    begin
      client.indices.create({:index => "bulk_helper_test"})
      actions = (0...1200).map do |i|
        Elasticsearch::Helpers::BulkAction.new("index", id: i.to_s, source: {"n" => i})
      end
      indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "bulk_helper_test", refresh: "true")
      indexer.run(actions).success_count.should eq 1200
      client.count({:index => "bulk_helper_test"}).as(JSON::Any)["count"].as_i.should eq 1200
    ensure
      client.indices.delete({:index => "bulk_helper_test", :ignore => 404})
    end
  end

  it "collects the generated ids of documents indexed without one" do
    client = Elasticsearch::Test.client
    client.indices.delete({:index => "bulk_helper_ids_test", :ignore => 404})
    begin
      client.indices.create({:index => "bulk_helper_ids_test"})
      actions = (0...25).map do |i|
        Elasticsearch::Helpers::BulkAction.new("index", source: {"n" => i})
      end
      ids = [] of String
      flushes = [] of {Int32, Int32}
      indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: "bulk_helper_ids_test",
        chunk_size: 10, refresh: "true",
        on_success: ->(action : Elasticsearch::Helpers::BulkAction, item : JSON::Any) { ids << item[action.op]["_id"].as_s },
        on_flush: ->(succeeded : Int32, failed : Int32) { flushes << {succeeded, failed} })
      indexer.run(actions).success_count.should eq 25
      flushes.should eq [{10, 0}, {20, 0}, {25, 0}]
      ids.uniq.size.should eq 25
      found = client.search({:index => "bulk_helper_ids_test", :body => {"size" => 100}}).as(JSON::Any)
      found["hits"]["hits"].as_a.map(&.["_id"].as_s).sort.should eq ids.sort
    ensure
      client.indices.delete({:index => "bulk_helper_ids_test", :ignore => 404})
    end
  end
end
