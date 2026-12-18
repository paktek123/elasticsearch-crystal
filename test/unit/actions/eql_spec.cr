require "../support/fake_transport"

describe "EQL request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "search uses GET on <index>/_eql/search and keeps query params and body" do
    client.eql.search({:index => "events", :keep_alive => "1d", :ccs_minimize_roundtrips => "true",
                       :body => {"query" => "any where true"}})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "events/_eql/search"
    r.params["keep_alive"].should eq "1d"
    r.params["ccs_minimize_roundtrips"].should eq "true"
    r.body.should eq %({"query":"any where true"})
  end

  it "search requires index and body" do
    expect_raises(ArgumentError) { client.eql.search }
    expect_raises(ArgumentError) { client.eql.search({:index => "events"}) }
  end

  it "get, get_status and delete build the expected requests" do
    client.eql.get({:id => "abc", :keep_alive => "2d"})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_eql/search/abc"
    client.recorder.last.params["keep_alive"].should eq "2d"

    client.eql.get_status({:id => "abc"})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_eql/search/status/abc"

    client.eql.delete({:id => "abc"})
    client.recorder.last.method.should eq "DELETE"
    client.recorder.last.path.should eq "_eql/search/abc"
  end

  it "rejects ids containing path or query delimiters" do
    ["a/b", "a?b=1", "a#b"].each do |bad|
      expect_raises(ArgumentError) { client.eql.get({:id => bad}) }
      expect_raises(ArgumentError) { client.eql.get_status({:id => bad}) }
      expect_raises(ArgumentError) { client.eql.delete({:id => bad}) }
    end
  end
end
