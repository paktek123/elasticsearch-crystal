require "../support/fake_transport"

# Streams request construction: method, path, query params and body, no cluster needed.
describe "Streams (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "logs_enable sends POST with the stream name in the path" do
    client.streams.logs_enable({:name => "logs.otel", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_streams/logs.otel/_enable"
    r.params.should eq({"master_timeout" => "5s", "timeout" => "10s"})
    r.body.should be_nil
  end

  it "logs_disable sends POST with the stream name in the path" do
    client.streams.logs_disable({:name => "logs", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_streams/logs/_disable"
    r.params.should eq({"master_timeout" => "5s", "timeout" => "10s"})
    r.body.should be_nil
  end

  it "status sends GET, with or without arguments" do
    client.streams.status({:master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_streams/status"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil

    client.streams.status
    client.recorder.last.params.empty?.should be_true
  end

  it "does not modify the caller's arguments" do
    arguments = {:name => "logs.ecs", :timeout => "10s"}
    client.streams.logs_enable(arguments)
    client.streams.logs_disable(arguments)
    arguments.should eq({:name => "logs.ecs", :timeout => "10s"})
  end

  it "requires a single :name" do
    ["", " ", "_all", "logs*", "logs.otel,logs.ecs"].each do |name|
      expect_raises(ArgumentError) { client.streams.logs_enable({:name => name}) }
      expect_raises(ArgumentError) { client.streams.logs_disable({:name => name}) }
    end
    expect_raises(ArgumentError) { client.streams.logs_enable }
    expect_raises(ArgumentError) { client.streams.logs_disable }
    client.recorder.requests.empty?.should be_true
  end

  it "rejects unsupported query params" do
    expect_raises(ArgumentError) { client.streams.status({:timeout => "10s"}) }
    expect_raises(ArgumentError) { client.streams.logs_enable({:name => "logs", :wait_for_completion => "true"}) }
    client.recorder.requests.empty?.should be_true
  end

  it "is available on a real client and its with_options children" do
    real = Elasticsearch::API::Client.new({:host => "localhost", :port => 9200})
    real.streams.should be_a(Elasticsearch::API::Streams::StreamsClient)
    real.with_options(opaque_id: "x").streams.should_not be(real.streams)
    real.close
  end
end
