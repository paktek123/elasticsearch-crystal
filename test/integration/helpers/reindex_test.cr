require "../../spec_helper"

describe "Elasticsearch::Helpers.reindex" do
  it "copies documents between two indices, keeping ids and routing" do
    client = Elasticsearch::Test.client
    source = "reindex_helper_source"
    target = "reindex_helper_target"
    cleanup = -> { [source, target].each { |index| client.indices.delete({:index => index, :ignore => 404}) } }
    cleanup.call
    begin
      client.indices.create({:index => source})
      client.indices.create({:index => target})
      actions = (0...25).map do |i|
        Elasticsearch::Helpers::BulkAction.new("index", id: i.to_s, source: {"n" => i}, routing: "r")
      end
      Elasticsearch::Helpers::BulkIndexer.new(client, index: source, refresh: "true").run(actions)

      result = Elasticsearch::Helpers.reindex(client, source, target, chunk_size: 10, op_type: "create")
      result.success_count.should eq 25
      result.errors.should be_empty

      client.indices.refresh({:index => target})
      client.count({:index => target}).as(JSON::Any)["count"].as_i.should eq 25
      response = client.search({:index => target, :body => {"query" => {"ids" => {"values" => ["7"]}}}}).as(JSON::Any)
      hit = response["hits"]["hits"][0]
      hit["_source"].should eq JSON.parse(%({"n":7}))
      hit["_routing"].as_s.should eq "r"

      again = Elasticsearch::Helpers.reindex(client, source, target, op_type: "create", raise_on_error: false)
      again.success_count.should eq 0
      again.errors.size.should eq 25
    ensure
      cleanup.call
    end
  end
end
