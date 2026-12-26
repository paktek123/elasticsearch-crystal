require "./support/fake_transport"
require "../yaml/dispatch"

private def call(api : String, yaml : String)
  client = Elasticsearch::Test::FakeClient.new
  args = JSON.parse(yaml).as_h
  Elasticsearch::YamlRunner::Dispatch::TABLE[api].call(client, args)
  client.recorder.last
end

describe Elasticsearch::YamlRunner::Dispatch do
  it "passes _doc as the type of the document APIs" do
    request = call("get", %({"index": "i", "id": "1"}))
    {request.method, request.path}.should eq({"GET", "i/_doc/1"})
    request.params.should be_empty
  end

  it "lets the server generate the id when index has none" do
    request = call("index", %({"index": "i", "body": {"a": "b"}, "refresh": true}))
    {request.method, request.path}.should eq({"POST", "i/_doc"})
    request.params.should eq({"refresh" => "true"})
    request.body.should eq %({"a":"b"})
  end

  it "sends a bulk body list as NDJSON" do
    request = call("bulk", %({"body": [{"index": {"_index": "i"}}, {"a": "b"}]}))
    request.body.should eq %({"index":{"_index":"i"}}\n{"a":"b"}\n)
  end

  it "rejects an argument it does not know" do
    expect_raises(Elasticsearch::YamlRunner::Failure, %(unsupported argument "nope")) do
      call("search", %({"nope": 1}))
    end
  end
end
