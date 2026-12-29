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

  it "reports a stale if_seq_no/if_primary_term as a 409 item" do
    client = Elasticsearch::Test.client
    index = "bulk_helper_conflict_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      client.indices.create({:index => index})
      indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: index, raise_on_error: false)
      indexer.run([Elasticsearch::Helpers::BulkAction.new("index", id: "1", source: {"n" => 1})]).errors.should be_empty
      doc = client.get({:index => index, :id => "1"}).as(JSON::Any)
      seq_no = doc["_seq_no"].as_i64
      term = doc["_primary_term"].as_i64

      update = Elasticsearch::Helpers::BulkAction.new("index", id: "1", source: {"n" => 2},
        if_seq_no: seq_no, if_primary_term: term)
      indexer.run([update]).errors.should be_empty
      # the same values are now stale
      result = indexer.run([update])
      result.success_count.should eq 0
      result.errors.size.should eq 1
      result.errors[0]["index"]["status"].as_i.should eq 409
    ensure
      client.indices.delete({:index => index, :ignore => 404})
    end
  end
end
