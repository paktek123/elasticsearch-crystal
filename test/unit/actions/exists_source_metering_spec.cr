require "../support/fake_transport"

# Raises on a 404, as the real transport does.
class ExistsSourceNotFoundClient < Elasticsearch::Test::FakeClient
  def perform_request(method, path, params, body)
    raise Elasticsearch::NotFoundError.new(404)
  end
end

describe "exists_source, cat.circuit_breaker and repositories metering requests (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "exists_source sends a typeless HEAD and returns a Bool" do
    client.exists_source({:index => "my index", :id => "a/b"}).should be_true
    r = client.recorder.last
    r.method.should eq "HEAD"
    r.path.should eq "my%20index/_source/a%2Fb"
    r.params.should be_empty

    client.exists_source({:index => "i", :id => "1", :routing => "r", :_source_includes => ["a", "b"]})
    client.recorder.last.params.should eq({"routing" => "r", "_source_includes" => "a,b"})

    client.recorder.respond_with(status: 404)
    client.exists_source({:index => "i", :id => "1"}).should be_false
  end

  it "exists_source returns false when the transport raises NotFoundError" do
    ExistsSourceNotFoundClient.new.exists_source({:index => "i", :id => "1"}).should be_false
  end

  it "exists_source requires :index and :id and rejects unknown params" do
    expect_raises(ArgumentError) { client.exists_source({:index => "i"}) }
    expect_raises(ArgumentError) { client.exists_source({:id => "1"}) }
    expect_raises(ArgumentError) { client.exists_source({:index => "i", :id => ".."}) }
    expect_raises(ArgumentError) { client.exists_source({:index => "i", :id => "1", :nope => "1"}) }
    client.recorder.requests.should be_empty
  end

  it "cat.circuit_breaker builds the request with and without patterns" do
    client.cat.circuit_breaker
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_cat/circuit_breaker"

    client.cat.circuit_breaker({:circuit_breaker_patterns => ["parent", "field.*"], :h => ["breaker", "limit"], :s => "limit:desc",
                                :format => "json", :v => "true", :bytes => "b", :time => "ms", :local => "true", :master_timeout => "1s"})
    r = client.recorder.last
    r.path.should eq "_cat/circuit_breaker/parent,field.%2A"
    r.params["h"].should eq "breaker,limit"
    r.params["s"].should eq "limit:desc"
    r.params.keys.sort.should eq ["bytes", "format", "h", "local", "master_timeout", "s", "time", "v"]
    expect_raises(ArgumentError) { client.cat.circuit_breaker({:nope => true}) }
  end

  it "cat.circuit_breaker accepts arguments whose values are all arrays" do
    client.cat.circuit_breaker({:circuit_breaker_patterns => ["parent"]})
    client.recorder.last.path.should eq "_cat/circuit_breaker/parent"
    client.recorder.last.params.should be_empty

    client.cat.circuit_breaker({:h => ["breaker", "limit"]})
    client.recorder.last.params.should eq({"h" => "breaker,limit"})

    client.cat.circuit_breaker({:circuit_breaker_patterns => ["parent"], :s => ["limit"]})
    client.recorder.last.path.should eq "_cat/circuit_breaker/parent"
    client.recorder.last.params.should eq({"s" => "limit"})
  end

  it "nodes repositories metering builds the requests" do
    client.nodes.get_repositories_metering_info({:node_id => ["a", "b"]})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "_nodes/a,b/_repositories_metering"
    client.recorder.last.params.should be_empty

    client.nodes.clear_repositories_metering_archive({:node_id => "_all", :max_archive_version => 5})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_nodes/_all/_repositories_metering/5"
    r.params.should be_empty
  end

  it "nodes repositories metering requires its path parts" do
    expect_raises(ArgumentError) { client.nodes.get_repositories_metering_info }
    expect_raises(ArgumentError) { client.nodes.clear_repositories_metering_archive({:node_id => "_all"}) }
    expect_raises(ArgumentError) { client.nodes.clear_repositories_metering_archive({:max_archive_version => 1}) }
    client.recorder.requests.should be_empty
  end
end
