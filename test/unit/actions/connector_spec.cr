require "../support/fake_transport"

describe "Connector" do
  it "sends the expected request for every endpoint" do
    client = Elasticsearch::Test::FakeClient.new
    connector = client.connector
    body = {"index_name" => "search-docs"}

    connector.put({:connector_id => "a/b", :body => body})
    connector.put({:body => body})
    connector.put
    connector.post({:body => body})
    connector.post
    connector.get({:connector_id => "a b"})
    connector.list
    connector.delete({:connector_id => "c?1"})
    connector.check_in({:connector_id => "c1"})
    connector.last_sync({:connector_id => "c1", :body => body})

    requests = client.recorder.requests
    requests.map { |r| "#{r.method} #{r.path}" }.should eq [
      "PUT _connector/a%2Fb",
      "PUT _connector",
      "PUT _connector",
      "POST _connector",
      "POST _connector",
      "GET _connector/a%20b",
      "GET _connector",
      "DELETE _connector/c%3F1",
      "PUT _connector/c1/_check_in",
      "PUT _connector/c1/_last_sync",
    ]
    requests.all?(&.params.empty?).should be_true
    json = body.to_json
    requests.map(&.body).should eq [json, json, nil, json, nil, nil, nil, nil, nil, json]
  end

  it "sends the query parameters without changing the caller's arguments" do
    client = Elasticsearch::Test::FakeClient.new
    connector = client.connector

    arguments = {
      :from            => 5,
      :size            => 10,
      :index_name      => ["a", "b"],
      :connector_name  => "one,two",
      :service_type    => [:github, :gmail],
      :query           => "doc*",
      :include_deleted => true,
    }
    original = arguments.dup
    connector.list(arguments)
    client.recorder.last.params.should eq({
      "from" => "5", "size" => "10", "index_name" => "a,b", "connector_name" => "one,two",
      "service_type" => "github,gmail", "query" => "doc*", "include_deleted" => "true",
    })
    arguments.should eq original

    connector.get({:connector_id => :c1, :include_deleted => true})
    client.recorder.last.path.should eq "_connector/c1"
    client.recorder.last.params.should eq({"include_deleted" => "true"})

    arguments = {:connector_id => "c1", :delete_sync_jobs => true, :hard => true}
    connector.delete(arguments)
    client.recorder.last.params.should eq({"delete_sync_jobs" => "true", "hard" => "true"})
    arguments.should eq({:connector_id => "c1", :delete_sync_jobs => true, :hard => true})
  end

  it "raises without a request for a missing or invalid argument" do
    client = Elasticsearch::Test::FakeClient.new
    connector = client.connector
    body = {"last_sync_status" => "completed"}

    expect_raises(ArgumentError, "connector_id") { connector.get }
    expect_raises(ArgumentError, "connector_id") { connector.delete({:connector_id => " "}) }
    expect_raises(ArgumentError, "connector_id") { connector.delete({:connector_id => ".."}) }
    expect_raises(ArgumentError, "connector_id") { connector.check_in({:connector_id => nil}) }
    expect_raises(ArgumentError, "connector_id") { connector.put({:connector_id => ""}) }
    expect_raises(ArgumentError, "connector_id") { connector.last_sync({:body => body}) }
    expect_raises(ArgumentError, "body") { connector.last_sync({:connector_id => "c1"}) }
    expect_raises(ArgumentError, "body") { connector.last_sync({:connector_id => "c1", :body => nil}) }
    expect_raises(ArgumentError, "bogus") { connector.list({:bogus => 1}) }
    expect_raises(ArgumentError, "connector_id") { connector.post({:connector_id => "c1"}) }
    client.recorder.requests.should be_empty
  end
end
