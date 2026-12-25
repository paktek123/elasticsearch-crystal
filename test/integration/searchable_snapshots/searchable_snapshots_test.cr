require "../../spec_helper"

describe "Searchable snapshots" do
  client = Elasticsearch::Test.client
  repository = "es-crystal-searchable-repo"
  index = "es-crystal-searchable-index"
  snapshot = {:repository => repository, :snapshot => "snap1", :ignore => 404}

  after_each do
    # The mounted index must go before the snapshot backing it.
    client.indices.delete({:index => index, :ignore => 404})
    client.snapshot.delete(snapshot.dup)
    client.snapshot.delete_repository({:repository => repository, :ignore => 404})
  end

  it "mounts a snapshot, reads stats and clears the cache" do
    client.snapshot.create_repository({:repository => repository, :body => {"type" => "fs",
                                                                            "settings" => {"location" => "es_crystal_searchable_loc"}}})
    client.snapshot.delete(snapshot.dup)
    client.indices.create({:index => index, :body => {"settings" => {"number_of_shards" => 1, "number_of_replicas" => 0}}})
    client.index({:index => index, :type => "_doc", :id => "1", :refresh => true, :body => {"title" => "crystal"}})
    client.snapshot.create({:repository => repository, :snapshot => "snap1", :wait_for_completion => true,
                            :body => {"indices" => index, "include_global_state" => false}})
    client.indices.delete({:index => index})

    begin
      client.searchable_snapshots.mount({:repository => repository, :snapshot => "snap1", :storage => "full_copy",
                                         :wait_for_completion => true, :body => {"index" => index}})
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      pending!("searchable snapshots need an Enterprise or trial license")
    end

    response = client.searchable_snapshots.stats({:index => index}).as(JSON::Any)
    response["indices"].as_h.has_key?(index).should be_true

    response = client.searchable_snapshots.cache_stats.as(JSON::Any)
    response["nodes"].as_h.should_not be_empty

    response = client.searchable_snapshots.clear_cache({:index => index}).as(JSON::Any)
    response["_shards"]["failed"].as_i.should eq 0
  end
end
