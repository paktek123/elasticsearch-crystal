require "./support/fake_transport"

describe "Fleet APIs (request shape)" do
  it "global_checkpoints sends a GET with comma-separated checkpoints" do
    client = Elasticsearch::Test::FakeClient.new
    client.fleet.global_checkpoints({:index => "logs", :wait_for_advance => true, :wait_for_index => true,
                                     :checkpoints => [1, 2], :timeout => "5s"})
    request = client.recorder.last
    request.method.should eq "GET"
    request.path.should eq "logs/_fleet/global_checkpoints"
    request.params.should eq({"wait_for_advance" => "true", "wait_for_index" => "true", "checkpoints" => "1,2", "timeout" => "5s"})
    request.body.should be_nil
  end

  it "search POSTs a body, and sends a GET without one" do
    client = Elasticsearch::Test::FakeClient.new
    arguments = {:index => "logs", :body => {"size" => 1}, :wait_for_checkpoints => [3, 4],
                 :wait_for_checkpoints_timeout => "5s", :allow_partial_search_results => false}
    client.fleet.search(arguments)
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "logs/_fleet/_fleet_search"
    request.params.should eq({"wait_for_checkpoints" => "3,4", "wait_for_checkpoints_timeout" => "5s",
                              "allow_partial_search_results" => "false"})
    request.body.should eq %({"size":1})
    arguments.has_key?(:index).should be_true

    client.fleet.search({:index => "logs", :q => "a:b"})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.params.should eq({"q" => "a:b"})
  end

  it "msearch sends NDJSON, with or without an index" do
    client = Elasticsearch::Test::FakeClient.new
    body = [{"wait_for_checkpoints" => [5, 6]}, {"size" => 1}]
    client.fleet.msearch({:body => body, :max_concurrent_searches => 2})
    request = client.recorder.last
    request.method.should eq "POST"
    request.path.should eq "_fleet/_fleet_msearch"
    request.params.should eq({"max_concurrent_searches" => "2"})
    request.body.should eq %({"wait_for_checkpoints":[5,6]}\n{"size":1}\n)
    request.headers.should eq({"Content-Type" => "application/x-ndjson"})

    client.fleet.msearch({:index => "logs", :body => body})
    client.recorder.last.path.should eq "logs/_fleet/_fleet_msearch"
  end

  it "rejects missing arguments, index lists and unknown parameters without sending a request" do
    client = Elasticsearch::Test::FakeClient.new
    expect_raises(ArgumentError) { client.fleet.global_checkpoints }
    expect_raises(ArgumentError) { client.fleet.search({:index => "a,b"}) }
    expect_raises(ArgumentError) { client.fleet.search({:index => "logs-*"}) }
    expect_raises(ArgumentError) { client.fleet.msearch({:index => "logs"}) }
    expect_raises(ArgumentError) { client.fleet.msearch({:body => "{}\n{}\n", :wait_for_checkpoints => [1]}) }
    expect_raises(ArgumentError) { client.fleet.global_checkpoints({:index => "logs", :nope => "1"}) }
    client.recorder.requests.empty?.should be_true
  end
end
