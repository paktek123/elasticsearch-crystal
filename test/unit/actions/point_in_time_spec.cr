require "../support/fake_transport"

describe "Point in time (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "open_point_in_time posts to <index>/_pit with keep_alive as a query param" do
    client.open_point_in_time({:index => "myindex", :keep_alive => "1m", :ignore_unavailable => false})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "myindex/_pit"
    r.params["keep_alive"].should eq "1m"
    r.params["ignore_unavailable"].should eq "false"
  end

  it "open_point_in_time accepts a list of indices" do
    client.open_point_in_time({:index => ["a", "b"], :keep_alive => "1m"})
    client.recorder.last.path.should eq "a,b/_pit"
    client.open_point_in_time({:index => "a,b", :keep_alive => "1m"})
    client.recorder.last.path.should eq "a,b/_pit"
  end

  it "open_point_in_time rejects an empty index" do
    expect_raises(ArgumentError) { client.open_point_in_time({:index => "", :keep_alive => "1m"}) }
    expect_raises(ArgumentError) { client.open_point_in_time({:index => [] of String, :keep_alive => "1m"}) }
  end

  it "open_point_in_time keeps index characters out of the URL structure" do
    client.open_point_in_time({:index => "a?b#c", :keep_alive => "1m"})
    client.recorder.last.path.should eq "a%3Fb%23c/_pit"
  end

  it "open_point_in_time requires index and keep_alive" do
    expect_raises(ArgumentError) { client.open_point_in_time({:keep_alive => "1m"}) }
    expect_raises(ArgumentError) { client.open_point_in_time({:index => "i"}) }
  end

  it "close_point_in_time sends DELETE _pit with the id in the body" do
    client.close_point_in_time({:body => {"id" => "abc"}})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_pit"
    r.body.should eq %({"id":"abc"})
  end

  it "search with a pit in the body uses /_search without an index" do
    client.search({:body => {"pit" => {"id" => "abc"}}})
    client.recorder.last.path.should eq "_search"
  end

  it "search without an index or pit searches _all" do
    client.search({:body => {"query" => {"match_all" => {} of String => String}}})
    client.recorder.last.path.should eq "_all/_search"
  end

  it "search sends list params comma-separated" do
    client.search({:index => "i", :stored_fields => ["a", "b"]})
    client.recorder.last.params["stored_fields"].should eq "a,b"
  end
end
