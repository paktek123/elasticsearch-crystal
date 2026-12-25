require "../support/fake_transport"
require "../support/recording_server"

describe "Graph and text structure request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "graph.explore POSTs a body to <index>/_graph/explore and GETs without one" do
    client.graph.explore({:index => "clicks", :routing => "a", :timeout => "5s",
                          :body => {"vertices" => [{"field" => "product"}]}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "clicks/_graph/explore"
    r.params.should eq({"routing" => "a", "timeout" => "5s"})
    r.body.should eq %({"vertices":[{"field":"product"}]})

    client.graph.explore({:index => ["a", "b"]})
    client.recorder.last.method.should eq "GET"
    client.recorder.last.path.should eq "a,b/_graph/explore"
    client.recorder.last.body.should be_nil
  end

  it "graph.explore requires a safe index" do
    expect_raises(ArgumentError) { client.graph.explore }
    expect_raises(ArgumentError) { client.graph.explore({:index => "a/b"}) }
    client.recorder.requests.should be_empty
  end

  it "find_structure sends a String body unchanged and an Array as NDJSON" do
    text = "name,age\nalice,30"
    client.text_structure.find_structure({:body => text, :format => "delimited", :column_names => ["name", "age"]})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_text_structure/find_structure"
    r.params.should eq({"format" => "delimited", "column_names" => "name,age"})
    r.body.should eq text

    client.text_structure.find_structure({:body => [{"a" => 1}, {"a" => 2}]})
    client.recorder.last.body.should eq %({"a":1}\n{"a":2}\n)
  end

  it "find_field_structure sends index and field as query params" do
    client.text_structure.find_field_structure({:index => "logs", :field => "message", :documents_to_sample => 10})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_text_structure/find_field_structure"
    r.params.should eq({"index" => "logs", "field" => "message", "documents_to_sample" => "10"})
    r.body.should be_nil
  end

  it "find_message_structure and test_grok_pattern POST JSON bodies" do
    client.text_structure.find_message_structure({:body => {"messages" => ["a", "b"]}, :explain => true})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_text_structure/find_message_structure"
    r.params.should eq({"explain" => "true"})
    r.body.should eq %({"messages":["a","b"]})

    client.text_structure.test_grok_pattern({:body => {"grok_pattern" => "%{WORD:w}", "text" => ["x"]}, :ecs_compatibility => "v1"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_text_structure/test_grok_pattern"
    r.params.should eq({"ecs_compatibility" => "v1"})
    r.body.should eq %({"grok_pattern":"%{WORD:w}","text":["x"]})
  end

  it "requires arguments and rejects unknown params" do
    expect_raises(ArgumentError) { client.text_structure.find_structure }
    expect_raises(ArgumentError) { client.text_structure.find_message_structure }
    expect_raises(ArgumentError) { client.text_structure.test_grok_pattern }
    expect_raises(ArgumentError) { client.text_structure.find_field_structure({:index => "logs"}) }
    expect_raises(ArgumentError) { client.text_structure.find_field_structure({:field => "message"}) }
    expect_raises(ArgumentError) { client.text_structure.find_structure({:body => "a\nb", :bogus => "1"}) }
    client.recorder.requests.should be_empty
  end

  it "puts the raw find_structure text on the wire as NDJSON" do
    text = "name,age\nalice,30"
    received = [] of {String, String}
    record = ->(headers : HTTP::Headers, body : Bytes) do
      received << {headers["Content-Type"], String.new(body)}
      nil
    end
    RecordingServer.open(record) do |port|
      real = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => port})
      begin
        real.text_structure.find_structure({:body => text})
      ensure
        real.close
      end
    end
    received.should eq [{"application/x-ndjson", text}]
  end
end
