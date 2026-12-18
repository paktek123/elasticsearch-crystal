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

  describe "migration.deprecations" do
    it "uses GET on _migration/deprecations without an index" do
      client.migration.deprecations
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_migration/deprecations"
    end

    it "puts a plain index name in the path" do
      client.migration.deprecations({:index => "a,b"})
      client.recorder.last.path.should eq "a,b/_migration/deprecations"
    end

    it "rejects an :index that would change the request target" do
      ["other#", "a/b", "a?x=1", "a%2F", "..", "a b"].each do |bad|
        expect_raises(ArgumentError) { client.migration.deprecations({:index => bad}) }
      end
      client.recorder.requests.should be_empty
    end
  end

  describe "migration system features" do
    it "get_feature_upgrade_status uses GET _migration/system_features" do
      client.migration.get_feature_upgrade_status
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_migration/system_features"
    end

    it "post_feature_upgrade uses POST _migration/system_features" do
      client.migration.post_feature_upgrade
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_migration/system_features"
    end

    it "rejects query params the spec does not define" do
      expect_raises(ArgumentError) { client.migration.get_feature_upgrade_status({:master_timeout => "1s"}) }
      expect_raises(ArgumentError) { client.migration.post_feature_upgrade({:master_timeout => "1s"}) }
    end
  end

  describe "features" do
    it "get_features uses GET _features and sends master_timeout" do
      client.features.get_features({:master_timeout => "5s"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_features"
      r.params["master_timeout"].should eq "5s"
    end

    it "reset_features uses POST _features/_reset and sends master_timeout" do
      client.features.reset_features({:master_timeout => "5s"})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_features/_reset"
      r.params["master_timeout"].should eq "5s"
    end

    it "rejects unknown params" do
      expect_raises(ArgumentError) { client.features.get_features({:bogus => "1"}) }
      expect_raises(ArgumentError) { client.features.reset_features({:bogus => "1"}) }
    end
  end
end
