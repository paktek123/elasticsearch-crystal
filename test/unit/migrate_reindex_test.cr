require "./support/fake_transport"

describe "Indices: migrate reindex APIs (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "migrate_reindex requires a body" do
    expect_raises(ArgumentError) { client.indices.migrate_reindex({} of Symbol => String) }
    expect_raises(ArgumentError) { client.indices.migrate_reindex({:body => nil}) }
  end

  it "migrate_reindex posts the spec body unwrapped to _migration/reindex" do
    client.indices.migrate_reindex({:body => {"source" => {"index" => "ds"}, "mode" => "upgrade"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_migration/reindex"
    r.body.should eq %({"source":{"index":"ds"},"mode":"upgrade"})
  end

  it "get_migrate_reindex_status requires an index" do
    expect_raises(ArgumentError) { client.indices.get_migrate_reindex_status({} of Symbol => String) }
    expect_raises(ArgumentError) { client.indices.get_migrate_reindex_status({:index => nil}) }
  end

  it "get_migrate_reindex_status gets the status path" do
    client.indices.get_migrate_reindex_status({:index => "ds"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_migration/reindex/ds/_status"
    r.body.should be_nil
  end

  it "cancel_migrate_reindex requires an index" do
    expect_raises(ArgumentError) { client.indices.cancel_migrate_reindex({} of Symbol => String) }
  end

  it "cancel_migrate_reindex posts to the cancel path" do
    client.indices.cancel_migrate_reindex({:index => "ds"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_migration/reindex/ds/_cancel"
    r.body.should be_nil
  end

  it "create_from requires source and dest" do
    expect_raises(ArgumentError) { client.indices.create_from({:source => "a"}) }
    expect_raises(ArgumentError) { client.indices.create_from({:dest => "b"}) }
    expect_raises(ArgumentError) { client.indices.create_from({:source => nil, :dest => "b"}) }
  end

  it "create_from always uses PUT, with or without a body" do
    client.indices.create_from({:source => "a", :dest => "b", :body => {"settings_override" => {"index.number_of_replicas" => 0}}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_create_from/a/b"
    r.body.should eq %({"settings_override":{"index.number_of_replicas":0}})
    client.indices.create_from({:source => "a", :dest => "b"})
    client.recorder.last.method.should eq "PUT"
  end

  it "url-encodes index names and rejects blank, '.' and '..'" do
    client.indices.get_migrate_reindex_status({:index => "a/b?x=1#y"})
    client.recorder.last.path.should eq "_migration/reindex/a%2Fb%3Fx%3D1%23y/_status"
    ["", " ", ".", ".."].each do |bad|
      expect_raises(ArgumentError) { client.indices.get_migrate_reindex_status({:index => bad}) }
      expect_raises(ArgumentError) { client.indices.cancel_migrate_reindex({:index => bad}) }
      expect_raises(ArgumentError) { client.indices.create_from({:source => bad, :dest => "b"}) }
      expect_raises(ArgumentError) { client.indices.create_from({:source => "a", :dest => bad}) }
    end
  end
end
