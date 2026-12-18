require "../support/fake_transport"

describe "AsyncSearch request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "submit uses POST on _async_search with params and body" do
    client.async_search.submit({:index => "i", :keep_on_completion => true, :body => {"query" => {"match_all" => {} of String => String}}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "i/_async_search"
    r.params.has_key?("keep_on_completion").should be_true
    r.params.has_key?("body").should be_false
    r.body.should eq %({"query":{"match_all":{}}})
  end

  it "submit rejects params that are not in the spec" do
    expect_raises(ArgumentError) { client.async_search.submit({:min_compatible_shard_node => "8.0.0"}) }
  end

  it "get, status and delete use the right method and path" do
    client.async_search.get({:id => "abc"})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_async_search/abc"
    client.async_search.status({:id => "abc"})
    client.recorder.last.path.should eq "_async_search/status/abc"
    client.async_search.delete({:id => "abc"})
    client.recorder.last.method.should eq "DELETE"
    client.recorder.last.path.should eq "_async_search/abc"
  end

  it "percent-encodes the id so it stays a single path segment" do
    client.async_search.get({:id => "x?keep_alive=1d#/../y"})
    r = client.recorder.last
    r.path.should_not contain("?")
    r.path.should_not contain("#")
    r.path.should eq "_async_search/x%3Fkeep_alive%3D1d%23%2F..%2Fy"
    client.async_search.delete({:id => "a/../b"})
    client.recorder.last.path.should eq "_async_search/a%2F..%2Fb"
  end

  it "raises when id is missing" do
    expect_raises(ArgumentError) { client.async_search.get }
    expect_raises(ArgumentError) { client.async_search.status }
    expect_raises(ArgumentError) { client.async_search.delete }
  end
end
