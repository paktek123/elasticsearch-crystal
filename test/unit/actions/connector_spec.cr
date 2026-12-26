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

  {% for row in [
                  {:update_api_key_id, "_api_key_id"},
                  {:update_configuration, "_configuration"},
                  {:update_error, "_error"},
                  {:update_features, "_features"},
                  {:update_filtering, "_filtering"},
                  {:update_filtering_validation, "_filtering/_validation"},
                  {:update_index_name, "_index_name"},
                  {:update_name, "_name"},
                  {:update_native, "_native"},
                  {:update_pipeline, "_pipeline"},
                  {:update_scheduling, "_scheduling"},
                  {:update_service_type, "_service_type"},
                  {:update_status, "_status"},
                ] %}
    it "sends {{row[0].id}} and validates its arguments" do
      client = Elasticsearch::Test::FakeClient.new
      connector = client.connector
      body = {"field" => nil}

      connector.{{row[0].id}}({:connector_id => "a/b", :body => body})
      request = client.recorder.last
      "#{request.method} #{request.path}".should eq "PUT _connector/a%2Fb/" + {{row[1]}}
      request.params.should be_empty
      request.body.should eq body.to_json

      expect_raises(ArgumentError, "connector_id") { connector.{{row[0].id}}({:body => body}) }
      expect_raises(ArgumentError, "connector_id") { connector.{{row[0].id}}({:connector_id => "..", :body => body}) }
      expect_raises(ArgumentError, "body") { connector.{{row[0].id}}({:connector_id => "c1"}) }
      expect_raises(ArgumentError, "body") { connector.{{row[0].id}}({:connector_id => "c1", :body => nil}) }
      expect_raises(ArgumentError, "bogus") { connector.{{row[0].id}}({:connector_id => "c1", :body => body, :bogus => 1}) }
      client.recorder.requests.size.should eq 1
    end
  {% end %}

  it "sends update_active_filtering without a body" do
    client = Elasticsearch::Test::FakeClient.new
    connector = client.connector

    connector.update_active_filtering({:connector_id => "a b"})
    request = client.recorder.last
    "#{request.method} #{request.path}".should eq "PUT _connector/a%20b/_filtering/_activate"
    request.params.should be_empty
    request.body.should be_nil

    expect_raises(ArgumentError, "connector_id") { connector.update_active_filtering }
    client.recorder.requests.size.should eq 1
  end
end
