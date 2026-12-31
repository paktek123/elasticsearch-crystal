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

  it "makes documents searchable with refresh_on_completion" do
    client = Elasticsearch::Test.client
    index = "bulk_helper_refresh_test"
    client.indices.delete({:index => index, :ignore => 404})
    begin
      # no periodic refresh, so only the helper's one can make the documents visible
      client.indices.create({:index => index, :body => {"settings" => {"index.refresh_interval" => "-1"}}})
      actions = (0...25).map { |i| Elasticsearch::Helpers::BulkAction.new("index", source: {"n" => i}) }
      indexer = Elasticsearch::Helpers::BulkIndexer.new(client, index: index, chunk_size: 10,
        timeout: "1m", wait_for_active_shards: 1, refresh_on_completion: true)
      indexer.run(actions).success_count.should eq 25
      client.count({:index => index}).as(JSON::Any)["count"].as_i.should eq 25
    ensure
      client.indices.delete({:index => index, :ignore => 404})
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
