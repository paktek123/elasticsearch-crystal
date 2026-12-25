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

  it "copies dense_vector values" do
    client = Elasticsearch::Test.client
    source = "reindex_helper_vector_source"
    target = "reindex_helper_vector_target"
    cleanup = -> { [source, target].each { |index| client.indices.delete({:index => index, :ignore => 404}) } }
    cleanup.call
    begin
      # 9.2+ excludes the vectors of these indices from _source by default.
      mappings = {"properties" => {"v" => {"type" => "dense_vector", "dims" => 3, "index" => false}}}
      [source, target].each { |index| client.indices.create({:index => index, :body => {"mappings" => mappings}}) }
      client.index({:index => source, :type => "_doc", :id => "1", :body => {"v" => [0.5, 1.0, 2.0]}, :refresh => true})

      Elasticsearch::Helpers.reindex(client, source, target).success_count.should eq 1

      client.indices.refresh({:index => target})
      body = {} of String => Hash(String, Bool)
      # 8.19 returns vectors by default, and not every version below 9.1 knows the option.
      body["_source"] = {"exclude_vectors" => false} if Elasticsearch::Test.es_version?(">= 9.1")
      response = client.search({:index => target, :body => body}).as(JSON::Any)
      response["hits"]["hits"][0]["_source"]["v"].as_a.map(&.as_f).should eq [0.5, 1.0, 2.0]
    ensure
      cleanup.call
    end
  end
end
