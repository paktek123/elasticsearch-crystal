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

    it "sends a knn search body unchanged, with nested float arrays intact" do
      client.search({:index => "vectors", :body => {
        "knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10},
      }})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "vectors/_search"
      r.params.has_key?("q").should be_false
      r.params.has_key?("index").should be_false
      r.params.has_key?("body").should be_false
      knn = JSON.parse(r.body.not_nil!)["knn"]
      knn["query_vector"].as_a.map(&.as_f).should eq [0.1, 0.9, 0.0]
      knn["field"].as_s.should eq "vec"
      knn["k"].as_i.should eq 1
    end

    it "sends a retriever knn search body unchanged" do
      client.search({:index => "vectors", :body => {
        "retriever" => {"knn" => {"field" => "vec", "query_vector" => [0.1, 0.9, 0.0], "k" => 1, "num_candidates" => 10}},
      }})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "vectors/_search"
      r.params.has_key?("q").should be_false
      r.params.has_key?("index").should be_false
      r.params.has_key?("body").should be_false
      knn = JSON.parse(r.body.not_nil!)["retriever"]["knn"]
      knn["query_vector"].as_a.map(&.as_f).should eq [0.1, 0.9, 0.0]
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
      r.params["refresh"].should eq "true"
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

    it "sends the body as newline-delimited JSON, not a JSON array (#31)" do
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
      r.params["refresh"].should eq "true"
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
    it "uses GET on _cat/indices with boolean params as true/false" do
      client.cat.indices({:v => true, :h => "index,health"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "_cat/indices"
      r.params.should eq({"v" => "true", "h" => "index,health"})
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

  describe "indices composable index templates (#25)" do
    it "put_index_template uses PUT with the body and query params" do
      client.indices.put_index_template({:name => "t1", :create => "true", :body => {"index_patterns" => ["a-*"]}})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "_index_template/t1"
      r.params["create"].should eq "true"
      r.body.should_not be_nil
    end

    it "get_index_template uses GET, name optional" do
      client.indices.get_index_template({:name => "t1"})
      client.recorder.last.path.should eq "_index_template/t1"
      client.indices.get_index_template
      client.recorder.last.path.should eq "_index_template"
      client.recorder.last.method.should eq "GET"
    end

    it "delete_index_template uses DELETE" do
      client.indices.delete_index_template({:name => "t1"})
      client.recorder.last.method.should eq "DELETE"
      client.recorder.last.path.should eq "_index_template/t1"
    end

    it "exists_index_template uses HEAD" do
      client.indices.exists_index_template({:name => "t1"})
      client.recorder.last.method.should eq "HEAD"
      client.recorder.last.path.should eq "_index_template/t1"
    end

    it "simulate_index_template and simulate_template use POST" do
      client.indices.simulate_index_template({:name => "idx-1"})
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "_index_template/_simulate_index/idx-1"
      client.indices.simulate_template({:name => "t1"})
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "_index_template/_simulate/t1"
    end

    it "percent-encodes the template name" do
      client.indices.delete_index_template({:name => "../x?y#z"})
      client.recorder.last.path.should eq "_index_template/..%2Fx%3Fy%23z"
    end
  end

  # Path escaping of index/id values, see #30.
  describe "data streams" do
    it "percent-encodes names, keeps commas and wildcards, rejects dot segments" do
      client.indices.delete_data_stream({:name => "a/b?c#d,logs-*"})
      client.recorder.last.path.should eq "_data_stream/a%2Fb%3Fc%23d,logs-*"
      client.indices.get_data_stream({:name => "x y,z"})
      client.recorder.last.path.should eq "_data_stream/x%20y,z"
      client.indices.promote_data_stream({:name => "a/b"})
      client.recorder.last.path.should eq "_data_stream/_promote/a%2Fb"
      expect_raises(ArgumentError) { client.indices.delete_data_stream({:name => ".."}) }
      expect_raises(ArgumentError) { client.indices.create_data_stream({:name => "."}) }
    end

    it "creates with PUT _data_stream/<name>" do
      client.indices.create_data_stream({:name => "logs-app"})
      r = client.recorder.last
      r.method.should eq "PUT"
      r.path.should eq "_data_stream/logs-app"
    end

    it "deletes with DELETE _data_stream/<name>" do
      client.indices.delete_data_stream({:name => "logs-app"})
      r = client.recorder.last
      r.method.should eq "DELETE"
      r.path.should eq "_data_stream/logs-app"
    end

    it "gets one or all data streams" do
      client.indices.get_data_stream({:name => "logs-app"})
      client.recorder.last.method.should eq "GET"
      client.recorder.last.path.should eq "_data_stream/logs-app"
      client.indices.get_data_stream
      client.recorder.last.path.should eq "_data_stream"
    end

    it "gets stats with GET _data_stream/<name>/_stats" do
      client.indices.data_streams_stats({:name => "logs-app"})
      client.recorder.last.path.should eq "_data_stream/logs-app/_stats"
    end

    it "migrates with POST _data_stream/_migrate/<name>" do
      client.indices.migrate_to_data_stream({:name => "logs-app"})
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "_data_stream/_migrate/logs-app"
    end

    it "promotes with POST _data_stream/_promote/<name>" do
      client.indices.promote_data_stream({:name => "logs-app"})
      client.recorder.last.method.should eq "POST"
      client.recorder.last.path.should eq "_data_stream/_promote/logs-app"
    end

    it "modifies with POST _data_stream/_modify and the actions as body" do
      body = {"actions" => [{"remove_backing_index" => {"data_stream" => "logs-app", "index" => "i"}}]}
      client.indices.modify_data_stream({:body => body})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_data_stream/_modify"
      r.body.should eq body.to_json
    end

    it "sends listed query params and rejects unlisted ones" do
      client.indices.get_data_stream({:name => "x", :verbose => "true"})
      client.recorder.last.params.should eq({"verbose" => "true"})
      expect_raises(ArgumentError) { client.indices.get_data_stream({:name => "x", :bogus => "1"}) }
    end

    it "raises ArgumentError when required arguments are missing" do
      expect_raises(ArgumentError) { client.indices.create_data_stream }
      expect_raises(ArgumentError) { client.indices.delete_data_stream }
      expect_raises(ArgumentError) { client.indices.migrate_to_data_stream }
      expect_raises(ArgumentError) { client.indices.promote_data_stream }
      expect_raises(ArgumentError) { client.indices.modify_data_stream }
    end
  end

  # Path escaping of index/id values, see #30. `Utils.__escape` currently uses
  # HTML escaping, which leaves spaces and slashes untouched, so these were
  # pending until it percent-encoded path segments.
  describe "path escaping (#30)" do
    it "leaves URL-safe index and id values untouched" do
      client.get({:index => "my-index_1", :id => "doc-1"})
      client.recorder.last.path.should eq "my-index_1/_all/doc-1"
    end

    it "percent-encodes a space in an index name (get)" do
      client.get({:index => "my index", :id => "1"})
      client.recorder.last.path.should eq "my%20index/_all/1"
    end

    it "percent-encodes a slash in a document id (get)" do
      client.get({:index => "myindex", :id => "a/b"})
      client.recorder.last.path.should eq "myindex/_all/a%2Fb"
    end

    it "percent-encodes index and id on delete" do
      client.delete({:index => "my index", :type => "mytype", :id => "a/b"})
      client.recorder.last.path.should eq "my%20index/mytype/a%2Fb"
    end

    it "percent-encodes index and id on index" do
      client.index({:index => "my index", :type => "mytype", :id => "a/b", :body => {"a" => "b"}})
      client.recorder.last.path.should eq "my%20index/mytype/a%2Fb"
    end

    it "percent-encodes the index name on indices.create" do
      client.indices.create({:index => "my index"})
      client.recorder.last.path.should eq "my%20index"
    end

    it "percent-encodes the index name on search" do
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

    it "rejects '.' and '..' as script ids" do
      expect_raises(ArgumentError) { client.get_script({:id => ".."}) }
      expect_raises(ArgumentError) { client.delete_script({:id => "."}) }
      expect_raises(ArgumentError) { client.put_script({:id => "..", :body => {"script" => {"lang" => "mustache", "source" => "x"}}}) }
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

  describe "field_caps" do
    it "percent-encodes index names, keeps commas and wildcards, rejects dot segments" do
      client.field_caps({:index => "a/b?c,logs-*", :fields => "*"})
      client.recorder.last.path.should eq "a%2Fb%3Fc,logs-*/_field_caps"
      client.terms_enum({:index => "x y", :body => {"field" => "f"}})
      client.recorder.last.path.should eq "x%20y/_terms_enum"
      client.health_report({:feature => "a/b"})
      client.recorder.last.path.should eq "_health_report/a%2Fb"
      expect_raises(ArgumentError) { client.field_caps({:index => "..", :fields => "*"}) }
    end

    it "GETs <index>/_field_caps with fields as a param" do
      client.field_caps({:index => "i", :fields => "*"})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "i/_field_caps"
      r.params["fields"].should eq "*"
    end

    it "compiles and joins a lone Array(String) value" do
      args = {:fields => ["a", "b"]}
      client.field_caps(args)
      client.recorder.last.path.should eq "_field_caps"
      client.recorder.last.params["fields"].should eq "a,b"
      args.should eq({:fields => ["a", "b"]})
    end

    it "sends a body with GET" do
      client.field_caps({:index => "i", :body => {"index_filter" => {"match_all" => {} of String => String}}})
      r = client.recorder.last
      r.method.should eq "GET"
      r.body.should eq %({"index_filter":{"match_all":{}}})
    end

    it "accepts a list of indices and does not mutate the caller's hash" do
      args = {:index => ["a", "b"], :fields => "*"}
      client.field_caps(args)
      client.recorder.last.path.should eq "a,b/_field_caps"
      client.recorder.last.params.has_key?("index").should be_false
      args.has_key?(:index).should be_true
    end
  end

  describe "terms_enum" do
    it "GETs <index>/_terms_enum with the body" do
      client.terms_enum({:index => "i", :body => {"field" => "tags", "string" => "ki"}})
      r = client.recorder.last
      r.method.should eq "GET"
      r.path.should eq "i/_terms_enum"
      r.body.should eq %({"field":"tags","string":"ki"})
    end

    it "accepts an Array(String) index" do
      client.terms_enum({:index => ["a", "b"], :body => {"field" => "tags"}})
      client.recorder.last.path.should eq "a,b/_terms_enum"
    end

    it "passes common params through" do
      client.terms_enum({:index => "i", :pretty => true, :filter_path => "terms", :body => {"field" => "tags"}})
      client.recorder.last.params["filter_path"].should eq "terms"
      client.recorder.last.params.has_key?("pretty").should be_true
    end

    it "requires index and body" do
      expect_raises(ArgumentError) { client.terms_enum({:body => {"field" => "tags"}}) }
      expect_raises(ArgumentError) { client.terms_enum({:index => "i"}) }
    end
  end

  describe "health_report" do
    it "GETs _health_report" do
      client.health_report
      client.recorder.last.method.should eq "GET"
      client.recorder.last.path.should eq "_health_report"
    end

    it "sends verbose=false explicitly (Hash(Symbol, Bool) compiles)" do
      client.health_report({:verbose => false})
      client.recorder.last.params["verbose"].should eq "false"
    end

    it "accepts an Int value (Hash(Symbol, Int32) compiles)" do
      client.health_report({:size => 10})
      client.recorder.last.params["size"].should eq "10"
    end

    it "puts the feature in the path and accepts a list" do
      client.health_report({:feature => "disk", :verbose => false, :size => 10})
      r = client.recorder.last
      r.path.should eq "_health_report/disk"
      r.params["verbose"].should eq "false"
      r.params["size"].should eq "10"
      client.health_report({:feature => ["disk", "ilm"]})
      client.recorder.last.path.should eq "_health_report/disk,ilm"
    end
  end

  describe "error_trace" do
    it "reaches the query string of a GET" do
      client.search({:index => "i", :error_trace => true})
      r = client.recorder.last
      r.method.should eq "GET"
      r.params["error_trace"].should eq "true"
    end

    it "reaches the query string of a POST" do
      client.bulk({:body => [{"index" => {"_index" => "i"}}], :error_trace => true})
      r = client.recorder.last
      r.method.should eq "POST"
      r.params["error_trace"].should eq "true"
    end

    it "reaches the query string of a namespaced action" do
      client.indices.create({:index => "i", :error_trace => true})
      r = client.recorder.last
      r.path.should eq "i"
      r.params["error_trace"].should eq "true"
    end
  end
end
