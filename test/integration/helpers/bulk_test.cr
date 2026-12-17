require "../../spec_helper"

describe Elasticsearch::Helpers::BulkIndexer do
  it "indexes 1200 documents" do
    client = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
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
end
