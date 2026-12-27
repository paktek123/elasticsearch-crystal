require "../support/fake_transport"

# Arguments that are optional in the specification must not be required by the client.
describe "Optional arguments (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  last = -> do
    r = client.recorder.last
    {r.method, r.path, r.body}
  end

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "cluster.reroute sends no body without :body" do
    client.cluster.reroute
    last.call.should eq({"POST", "_cluster/reroute", nil})
    client.cluster.reroute({:body => {"commands" => [] of String}})
    last.call.should eq({"POST", "_cluster/reroute", %({"commands":[]})})
  end

  it "indices.rollover works with and without :body" do
    client.indices.rollover({:alias => "logs"})
    last.call.should eq({"POST", "logs/_rollover", nil})
    client.indices.rollover({:alias => "logs", :body => {"conditions" => {"max_docs" => 1}}})
    last.call.should eq({"POST", "logs/_rollover", %({"conditions":{"max_docs":1}})})
  end

  it "ingest.simulate works with and without :id, and requires :body" do
    client.ingest.simulate({:body => %({})})
    client.recorder.last.path.should eq "_ingest/pipeline/_simulate"
    client.ingest.simulate({:id => "p", :body => %({})})
    client.recorder.last.path.should eq "_ingest/pipeline/p/_simulate"
    expect_raises(ArgumentError) { client.ingest.simulate({:id => "p"}) }
  end

  it "ingest.get_pipeline works with and without :id" do
    client.ingest.get_pipeline
    last.call.should eq({"GET", "_ingest/pipeline", nil})
    client.ingest.get_pipeline({:id => "p"})
    last.call.should eq({"GET", "_ingest/pipeline/p", nil})
  end

  it "cat.snapshots works with and without :repository" do
    client.cat.snapshots
    last.call.should eq({"GET", "_cat/snapshots", nil})
    client.cat.snapshots({:repository => "backups"})
    last.call.should eq({"GET", "_cat/snapshots/backups", nil})
  end

  it "cat.snapshots sends the same request when a hash is reused" do
    args = {:repository => "backups", :h => "id"}
    2.times do
      client.cat.snapshots(args)
      last.call.should eq({"GET", "_cat/snapshots/backups", nil})
    end
    args.should eq({:repository => "backups", :h => "id"})
  end

  it "scroll takes the ID from a Hash or String :body" do
    client.scroll({:body => {"scroll_id" => "abc"}})
    last.call.should eq({"POST", "_search/scroll", %({"scroll_id":"abc"})})
    client.scroll({:body => %({"scroll_id":"abc","scroll":"1m"})})
    last.call.should eq({"POST", "_search/scroll", %({"scroll_id":"abc","scroll":"1m"})})
    client.recorder.last.params.should be_empty
  end

  it "scroll applies :scroll and :scroll_id arguments next to a body" do
    client.scroll({:body => {"scroll_id" => "abc"}, :scroll => "2m"})
    last.call.should eq({"POST", "_search/scroll", %({"scroll_id":"abc","scroll":"2m"})})
    client.scroll({:body => {"scroll" => "1m"}, :scroll_id => "abc"})
    last.call.should eq({"POST", "_search/scroll", %({"scroll":"1m","scroll_id":"abc"})})
  end

  it "scroll raises ArgumentError when neither has the ID, or the body is not an object" do
    expect_raises(ArgumentError, "scroll_id") { client.scroll({:body => {"scroll" => "1m"}}) }
    expect_raises(ArgumentError, "body") { client.scroll({:body => "nope"}) }
    expect_raises(ArgumentError, "body") { client.scroll({:body => "[]"}) }
    client.recorder.requests.should be_empty
  end
end
