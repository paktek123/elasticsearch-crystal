require "../support/fake_transport"

describe "ES|QL (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  describe "esql.query" do
    it "POSTs the body to _query with no params" do
      client.esql.query({:body => {"query" => "FROM i"}})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_query"
      r.params.should be_empty
      r.body.should eq %({"query":"FROM i"})
    end

    it "sends format, delimiter, drop_null_columns and allow_partial_results as URL params" do
      client.esql.query({:format => "csv", :delimiter => ";", :drop_null_columns => false, :allow_partial_results => true, :body => {"query" => "FROM i"}})
      client.recorder.last.params["format"].should eq "csv"
      client.recorder.last.params["delimiter"].should eq ";"
      client.recorder.last.params.has_key?("drop_null_columns").should be_true
      client.recorder.last.params.has_key?("allow_partial_results").should be_true
    end

    it "requires a body" do
      expect_raises(ArgumentError, /body/) { client.esql.query }
    end

    it "rejects unknown params" do
      expect_raises(ArgumentError) { client.esql.query({:bogus => "x", :body => {"query" => "FROM i"}}) }
    end
  end

  describe "esql.async_query" do
    it "POSTs to _query/async, with URL params apart from the body options" do
      client.esql.async_query({:drop_null_columns => true, :wait_for_completion_timeout => "0s",
                               :keep_alive => "1d", :keep_on_completion => false, :body => {"query" => "FROM i"}})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_query/async"
      r.params.keys.map(&.to_s).should eq ["drop_null_columns"]
      JSON.parse(r.body.to_s).should eq JSON.parse(%({"query":"FROM i","wait_for_completion_timeout":"0s","keep_alive":"1d","keep_on_completion":false}))
    end

    it "sends the body unchanged without body options" do
      client.esql.async_query({:body => {"query" => "FROM i"}})
      client.recorder.last.body.should eq %({"query":"FROM i"})
    end

    it "requires a body and rejects unknown params" do
      expect_raises(ArgumentError, /body/) { client.esql.async_query }
      expect_raises(ArgumentError) { client.esql.async_query({:bogus => "x", :body => {"query" => "FROM i"}}) }
    end
  end

  describe "esql async query by id" do
    it "builds the get, delete and stop requests with an escaped id" do
      client.esql.async_query_get({:id => "a/b=", :wait_for_completion_timeout => "1s"})
      client.esql.async_query_delete({:id => "a/b="})
      client.esql.async_query_stop({:id => "a/b=", :drop_null_columns => true})
      requests = client.recorder.requests
      requests.map(&.method).should eq ["GET", "DELETE", "POST"]
      requests.map(&.path).should eq ["_query/async/a%2Fb%3D", "_query/async/a%2Fb%3D", "_query/async/a%2Fb%3D/stop"]
      requests[0].params["wait_for_completion_timeout"].should eq "1s"
      requests[1].params.should be_empty
    end

    it "requires a usable id" do
      expect_raises(ArgumentError, /id/) { client.esql.async_query_get }
      expect_raises(ArgumentError, /id/) { client.esql.async_query_delete({:id => ""}) }
      expect_raises(ArgumentError, /id/) { client.esql.async_query_stop({:id => ".."}) }
      client.recorder.requests.should be_empty
    end

    it "rejects unknown params" do
      expect_raises(ArgumentError) { client.esql.async_query_get({:id => "x", :bogus => "y"}) }
      expect_raises(ArgumentError) { client.esql.async_query_delete({:id => "x", :bogus => "y"}) }
      expect_raises(ArgumentError) { client.esql.async_query_stop({:id => "x", :bogus => "y"}) }
    end
  end

  describe "esql views" do
    it "PUTs the definition to _query/view/{name}" do
      client.esql.put_view({:name => "a/b", :validate => true, :body => {"query" => "FROM i"}})
      r = client.recorder.last
      {r.method, r.path, r.body}.should eq({"PUT", "_query/view/a%2Fb", %({"query":"FROM i"})})
      r.params.keys.map(&.to_s).should eq ["validate"]
    end

    it "builds the get and delete requests" do
      client.esql.get_view
      client.esql.get_view({:name => "v1"})
      client.esql.get_view({:name => ["v1", "v/2"]})
      client.esql.delete_view({:name => "v1,v2"})
      requests = client.recorder.requests
      requests.map(&.method).should eq ["GET", "GET", "GET", "DELETE"]
      requests.map(&.path).should eq ["_query/view", "_query/view/v1", "_query/view/v1,v%2F2", "_query/view/v1,v2"]
      requests.all?(&.params.empty?).should be_true
    end

    it "requires a usable name and body" do
      expect_raises(ArgumentError, /name/) { client.esql.put_view({:body => {"query" => "FROM i"}}) }
      expect_raises(ArgumentError, /body/) { client.esql.put_view({:name => "v"}) }
      expect_raises(ArgumentError, /name/) { client.esql.get_view({:name => ""}) }
      expect_raises(ArgumentError, /name/) { client.esql.delete_view }
      expect_raises(ArgumentError, /name/) { client.esql.delete_view({:name => ""}) }
      expect_raises(ArgumentError) { client.esql.delete_view({:name => ".."}) }
      expect_raises(ArgumentError) { client.esql.delete_view({:name => "*"}) }
      expect_raises(ArgumentError) { client.esql.delete_view({:name => "_all"}) }
      client.recorder.requests.should be_empty
    end

    it "rejects unknown params" do
      expect_raises(ArgumentError) { client.esql.put_view({:name => "v", :bogus => "x", :body => {"query" => "FROM i"}}) }
      expect_raises(ArgumentError) { client.esql.get_view({:bogus => "x"}) }
      expect_raises(ArgumentError) { client.esql.delete_view({:name => "v", :bogus => "x"}) }
    end
  end

  describe "esql running queries" do
    it "builds the list and get requests" do
      client.esql.list_queries
      client.esql.get_query({:id => "node/1:23"})
      requests = client.recorder.requests
      requests.map(&.method).should eq ["GET", "GET"]
      requests.map(&.path).should eq ["_query/queries", "_query/queries/node%2F1%3A23"]
      requests.all?(&.params.empty?).should be_true
    end

    it "requires a usable id and rejects unknown params" do
      expect_raises(ArgumentError, /id/) { client.esql.get_query }
      expect_raises(ArgumentError, /id/) { client.esql.get_query({:id => ""}) }
      expect_raises(ArgumentError) { client.esql.get_query({:id => "x", :bogus => "y"}) }
      expect_raises(ArgumentError) { client.esql.list_queries({:bogus => "y"}) }
      client.recorder.requests.should be_empty
    end
  end

  describe "esql datasets and data sources" do
    it "PUTs the definition to the escaped name" do
      client.esql.put_dataset({:name => "a/b", :master_timeout => "1s", :timeout => "2s", :body => {"data_source" => "s", "resource" => "s3://b/*"}})
      client.esql.put_data_source({:name => "c d", :master_timeout => "1s", :timeout => "2s", :body => {"type" => "s3"}})
      requests = client.recorder.requests
      requests.map { |r| {r.method, r.path, r.body} }.should eq [
        {"PUT", "_query/dataset/a%2Fb", %({"data_source":"s","resource":"s3://b/*"})},
        {"PUT", "_query/data_source/c%20d", %({"type":"s3"})},
      ]
      requests.each(&.params.keys.map(&.to_s).should(eq(["master_timeout", "timeout"])))
    end

    it "builds the get requests, listing all without a name" do
      client.esql.get_dataset
      client.esql.get_dataset({:name => ["d1", "d/2"]})
      client.esql.get_data_source
      client.esql.get_data_source({:name => "s*", :master_timeout => "1s"})
      requests = client.recorder.requests
      requests.map(&.method).should eq ["GET"] * 4
      requests.map(&.path).should eq ["_query/dataset", "_query/dataset/d1,d%2F2", "_query/data_source", "_query/data_source/s%2A"]
      requests.map(&.body).should eq [nil] * 4
      requests.last.params["master_timeout"].should eq "1s"
    end

    it "builds the delete requests" do
      client.esql.delete_dataset({:name => "d1,d/2", :timeout => "1s"})
      client.esql.delete_data_source({:name => "s1", :master_timeout => "1s"})
      requests = client.recorder.requests
      requests.map { |r| {r.method, r.path, r.body} }.should eq [
        {"DELETE", "_query/dataset/d1,d%2F2", nil},
        {"DELETE", "_query/data_source/s1", nil},
      ]
      requests[0].params.keys.map(&.to_s).should eq ["timeout"]
      requests[1].params.keys.map(&.to_s).should eq ["master_timeout"]
    end

    it "requires a usable name and body" do
      body = {"type" => "s3"}
      expect_raises(ArgumentError, /name/) { client.esql.put_dataset({:body => body}) }
      expect_raises(ArgumentError, /name/) { client.esql.put_data_source({:name => "", :body => body}) }
      expect_raises(ArgumentError, /body/) { client.esql.put_dataset({:name => "d"}) }
      expect_raises(ArgumentError, /body/) { client.esql.put_data_source({:name => "s"}) }
      expect_raises(ArgumentError, /name/) { client.esql.get_dataset({:name => ""}) }
      expect_raises(ArgumentError, /name/) { client.esql.get_data_source({:name => ""}) }
      expect_raises(ArgumentError, /name/) { client.esql.delete_dataset }
      expect_raises(ArgumentError, /name/) { client.esql.delete_data_source }
      expect_raises(ArgumentError) { client.esql.delete_dataset({:name => "*"}) }
      expect_raises(ArgumentError) { client.esql.delete_data_source({:name => "_all"}) }
      expect_raises(ArgumentError) { client.esql.delete_data_source({:name => ".."}) }
      client.recorder.requests.should be_empty
    end

    it "rejects unknown params" do
      body = {"type" => "s3"}
      expect_raises(ArgumentError) { client.esql.put_dataset({:name => "d", :bogus => "x", :body => body}) }
      expect_raises(ArgumentError) { client.esql.put_data_source({:name => "s", :bogus => "x", :body => body}) }
      expect_raises(ArgumentError) { client.esql.get_dataset({:timeout => "1s"}) }
      expect_raises(ArgumentError) { client.esql.get_data_source({:timeout => "1s"}) }
      expect_raises(ArgumentError) { client.esql.delete_dataset({:name => "d", :bogus => "x"}) }
      expect_raises(ArgumentError) { client.esql.delete_data_source({:name => "s", :bogus => "x"}) }
    end
  end

  describe "esql.to_hashes" do
    it "turns columns and values into hashes" do
      response = JSON.parse(%({"columns":[{"name":"a","type":"long"},{"name":"b","type":"keyword"}],"values":[[1,"x"],[2,"y"]]}))
      rows = client.esql.to_hashes(response)
      rows.size.should eq 2
      rows[0]["a"].as_i.should eq 1
      rows[1]["b"].as_s.should eq "y"
    end

    it "raises ArgumentError on an error body" do
      response = JSON.parse(%({"error":{"type":"parsing_exception"},"status":400}))
      expect_raises(ArgumentError, /Not an ES\|QL result/) { client.esql.to_hashes(response) }
    end
  end
end
