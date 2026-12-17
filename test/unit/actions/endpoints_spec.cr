require "../support/fake_transport"

# Request construction specs: they assert the HTTP method, path, query params
# and body each endpoint hands to `perform_request`. No cluster is needed.
#
# `pending` examples document known bugs (expected behaviour is written out,
# but not executed); turn them into `it` once the bug is fixed.
describe "Request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  describe "fake transport" do
    it "returns the canned response and records the request" do
      client.recorder.respond_with(404, %({"found":false}))
      client.get({:index => "i", :id => "1"}).should eq %({"found":false})
      client.recorder.requests.size.should eq 1
    end
  end

  describe "search" do
    it "uses GET on <index>/_search with query params and no body" do
      client.search({:index => "myindex", :q => "", :size => 5})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "myindex/_search"
      r.params["size"].should eq "5"
      r.body.should be_nil
    end

    it "sends the search definition as a JSON body" do
      client.search({:index => "myindex", :q => "", :body => {"query" => {"match_all" => {} of String => String}}})
      client.recorder.last.body.should eq %({"query":{"match_all":{}}})
    end

    pending "puts the :q query string in the URL params, not the path" do
      client.search({:index => "myindex", :q => "title:test"})
      client.recorder.last.path.should eq "myindex/_search"
      client.recorder.last.params["q"].should eq "title:test"
    end
  end

  describe "index" do
    it "uses PUT on <index>/<type>/<id> with the document as body" do
      client.index({:index => "myindex", :type => "mytype", :id => "1", :body => {"title" => "Test"}, :refresh => true})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "myindex/mytype/1"
      r.params["refresh"].should eq ""
      r.body.should eq %({"title":"Test"})
    end

    pending "uses POST on <index>/<type> when no :id is given (auto-generated id)" do
      client.index({:index => "myindex", :type => "mytype", :body => {"title" => "Test"}})
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "myindex/mytype"
    end
  end

  describe "bulk" do
    it "uses POST on <index>/_bulk with query params" do
      client.bulk({:index => "myindex", :refresh => "true", :body => ["{\"index\":{}}", "{\"title\":\"Test\"}"]})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "myindex/_bulk"
      r.params["refresh"].should eq "true"
    end

    pending "sends the body as newline-delimited JSON, not a JSON array (#31)" do
      client.bulk({:index => "myindex", :body => ["{\"index\":{}}", "{\"title\":\"Test\"}"]})
      client.recorder.last.body.should eq "{\"index\":{}}\n{\"title\":\"Test\"}\n"
    end
  end

  describe "get" do
    it "uses GET on <index>/_all/<id> with no body" do
      client.get({:index => "myindex", :id => "1"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "myindex/_all/1"
      r.body.should be_nil
    end

    it "passes supported params through" do
      client.get({:index => "myindex", :id => "1", :routing => "r1"})
      client.recorder.last.params["routing"].should eq "r1"
    end
  end

  describe "delete" do
    it "uses DELETE on <index>/<type>/<id> with no body" do
      client.delete({:index => "myindex", :type => "mytype", :id => "1", :refresh => true})
      r = client.recorder.last
      r.method.should eq "DELETE"
      r.path.should eq "myindex/mytype/1"
      r.params["refresh"].should eq ""
      r.body.should be_nil
    end
  end

  describe "indices.create" do
    it "uses PUT on <index> with settings as body and params as query" do
      client.indices.create({:index => "myindex", :timeout => "5s", :body => {"settings" => {"number_of_shards" => 1}}})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "myindex"
      r.params.should eq({"timeout" => "5s"})
      r.body.should eq %({"settings":{"number_of_shards":1}})
    end
  end

  describe "cat.indices" do
    it "uses GET on _cat/indices with boolean params as empty flags" do
      client.cat.indices({:v => true, :h => "index,health"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_cat/indices"
      r.params.should eq({"v" => "", "h" => "index,health"})
      r.body.should be_nil
    end

    it "appends the index to the path" do
      client.cat.indices({:index => "myindex"})
      client.recorder.last.path.should eq "_cat/indices/myindex"
    end
  end

  describe "cluster.health" do
    it "uses GET on _cluster/health with query params" do
      client.cluster.health({:level => "indices", :wait_for_status => "green"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_cluster/health"
      r.params.should eq({"level" => "indices", "wait_for_status" => "green"})
      r.body.should be_nil
    end
  end

  # Path escaping of index/id values, see #30. `Utils.__escape` currently uses
  # HTML escaping, which leaves spaces and slashes untouched, so these are
  # pending until it percent-encodes path segments.
  describe "path escaping (#30)" do
    it "leaves URL-safe index and id values untouched" do
      client.get({:index => "my-index_1", :id => "doc-1"})
      client.recorder.last.path.should eq "my-index_1/_all/doc-1"
    end

    pending "percent-encodes a space in an index name (get)" do
      client.get({:index => "my index", :id => "1"})
      client.recorder.last.path.should eq "my%20index/_all/1"
    end

    pending "percent-encodes a slash in a document id (get)" do
      client.get({:index => "myindex", :id => "a/b"})
      client.recorder.last.path.should eq "myindex/_all/a%2Fb"
    end

    pending "percent-encodes index and id on delete" do
      client.delete({:index => "my index", :type => "mytype", :id => "a/b"})
      client.recorder.last.path.should eq "my%20index/mytype/a%2Fb"
    end

    pending "percent-encodes index and id on index" do
      client.index({:index => "my index", :type => "mytype", :id => "a/b", :body => {"a" => "b"}})
      client.recorder.last.path.should eq "my%20index/mytype/a%2Fb"
    end

    pending "percent-encodes the index name on indices.create" do
      client.indices.create({:index => "my index"})
      client.recorder.last.path.should eq "my%20index"
    end

    pending "percent-encodes the index name on search" do
      client.search({:index => "a/b", :q => ""})
      client.recorder.last.path.should eq "a%2Fb/_search"
    end
  end

  describe "msearch, search templates and stored scripts" do
    it "sends msearch as NDJSON with a trailing newline and the ndjson content type" do
      client.msearch({:index => "i", :ignore_unavailable => "true", :routing => "r", :body => [{} of String => String, {"query" => {"match_all" => {} of String => String}}]})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "i/_msearch"
      r.params["routing"].should eq "r"
      r.headers.should eq({"Content-Type" => "application/x-ndjson"})
      r.body.should eq %({}\n{"query":{"match_all":{}}}\n)
    end

    it "sends msearch_template as raw NDJSON" do
      client.msearch_template({:index => "i", :body => [{} of String => String, {"id" => "t", "params" => {"q" => "x"}}]})
      r = client.recorder.last
      r.path.should eq "i/_msearch/template"
      r.body.should eq %({}\n{"id":"t","params":{"q":"x"}}\n)
    end

    it "rejects newlines inside String items of an NDJSON body" do
      expect_raises(ArgumentError) do
        client.msearch({:body => [%({"index":"a"}\n{"index":"b"}), "{}"]})
      end
    end

    it "rejects shard request params on msearch_template" do
      expect_raises(ArgumentError) do
        client.msearch_template({:body => [{} of String => String, {"id" => "t"}], :max_concurrent_shard_requests => "3"})
      end
    end

    it "puts the script context in the path of put_script" do
      client.put_script({:id => "s", :context => "ingest", :body => {"script" => {} of String => String}})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "_scripts/s/ingest"
      r.params.has_key?("context").should be_false
    end

    it "percent-encodes script ids in the path" do
      client.get_script({:id => "a/b?c#d e"})
      client.recorder.last.path.should eq "_scripts/a%2Fb%3Fc%23d%20e"
    end
  end
end
