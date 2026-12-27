require "../support/fake_transport"
require "log/spec"

# Elasticsearch 8 and 9 have no mapping types: a given :type is ignored with a warning.
describe "Mapping types (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  body = {"a" => "b"}

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  # Calls the block and returns {method, path, params} of its request, asserting
  # whether the :type warning was logged.
  run = ->(warns : Bool, call : Proc(Nil)) do
    Log.capture("elasticsearch") do |logs|
      call.call
      if warns
        logs.check(:warn, /:type argument is ignored/)
      else
        logs.empty
      end
    end
    r = client.recorder.last
    {r.method, r.path, r.params.keys}
  end

  {% for c in [
                {"index", "client.index", {index: "i", id: "1", body: true}, "PUT", "i/_doc/1"},
                {"index without :id", "client.index", {index: "i", body: true}, "POST", "i/_doc"},
                {"create", "client.create", {index: "i", id: "1", body: true}, "PUT", "i/_create/1"},
                {"get", "client.get", {index: "i", id: "1"}, "GET", "i/_doc/1"},
                {"exists", "client.exists", {index: "i", id: "1"}, "HEAD", "i/_doc/1"},
                {"exists_source", "client.exists_source", {index: "i", id: "1"}, "HEAD", "i/_source/1"},
                {"delete", "client.delete", {index: "i", id: "1"}, "DELETE", "i/_doc/1"},
                {"update", "client.update", {index: "i", id: "1", body: true}, "POST", "i/_update/1"},
                {"explain", "client.explain", {index: "i", id: "1", body: true}, "GET", "i/_explain/1"},
                {"get_source", "client.get_source", {index: "i", id: "1"}, "GET", "i/_source/1"},
                {"termvectors", "client.termvectors", {index: "i", id: "a/b"}, "GET", "i/_termvectors/a%2Fb"},
                {"search", "client.search", {index: "i"}, "GET", "i/_search"},
                {"search without :index", "client.search", {body: true}, "GET", "_all/_search"},
                {"search_shards", "client.search_shards", {index: "i"}, "GET", "i/_search_shards"},
                {"search_template", "client.search_template", {index: "i", body: true}, "POST", "i/_search/template"},
                {"count", "client.count", {index: "i"}, "GET", "i/_count"},
                {"count without :index", "client.count", {body: true}, "GET", "_count"},
                {"delete_by_query", "client.delete_by_query", {index: "i", body: true}, "POST", "i/_delete_by_query"},
                {"update_by_query", "client.update_by_query", {index: "i"}, "POST", "i/_update_by_query"},
                {"mget", "client.mget", {index: "i", body: true}, "GET", "i/_mget"},
                {"mget without :index", "client.mget", {body: true}, "GET", "_mget"},
                {"mtermvectors", "client.mtermvectors", {index: "i", body: true}, "GET", "i/_mtermvectors"},
                {"mtermvectors without :index", "client.mtermvectors", {body: true}, "GET", "_mtermvectors"},
                {"indices.validate_query", "client.indices.validate_query", {index: "i"}, "GET", "i/_validate/query"},
                {"indices.validate_query without :index", "client.indices.validate_query", {body: true}, "GET", "_validate/query"},
                {"indices.put_mapping", "client.indices.put_mapping", {index: "i", body: true}, "PUT", "i/_mapping"},
                {"indices.get_mapping", "client.indices.get_mapping", {index: "i"}, "GET", "i/_mapping"},
                {"indices.get_mapping without :index", "client.indices.get_mapping", {pretty: true}, "GET", "_mapping"},
                {"indices.get_field_mapping", "client.indices.get_field_mapping", {index: "i", fields: "f"}, "GET", "i/_mapping/field/f"},
                {"indices.get_field_mapping without :index", "client.indices.get_field_mapping", {fields: "f"}, "GET", "_mapping/field/f"},
                {"indices.get_settings", "client.indices.get_settings", {index: "i"}, "GET", "i/_settings"},
              ] %}
    it "{{c[0].id}} uses {{c[3].id}} {{c[4].id}} with and without :type" do
      args = { {% for k, v in c[2] %} :{{k.id}} => {% if k.id == "body" %} body {% else %} {{v}} {% end %}, {% end %} }
      typed = args.merge({:type => "t"})

      plain = run.call(false, -> { {{c[1].id}}(args); nil })
      with_type = run.call(true, -> { {{c[1].id}}(typed); nil })

      plain[0].should eq {{c[3]}}
      plain[1].should eq {{c[4]}}
      with_type.should eq plain
      with_type[2].should_not contain "type"
      typed[:type].should eq "t"
    end
  {% end %}

  it "bulk and msearch ignore :type with a warning" do
    run.call(true, -> { client.bulk({:index => "i", :type => "t", :body => ["{}"]}); nil })[1].should eq "i/_bulk"
    run.call(true, -> { client.msearch({:index => "i", :type => "t", :body => ["{}"]}); nil })[1].should eq "i/_msearch"
    run.call(true, -> { client.msearch_template({:index => "i", :type => "t", :body => ["{}"]}); nil })[1].should eq "i/_msearch/template"
  end

  {% for name in ["index", "create", "get", "exists", "exists_source", "delete", "update", "explain", "get_source", "termvectors"] %}
    it "{{name.id}} raises ArgumentError for an invalid :index or :id, without a request" do
      [nil, "", " ", ".", ".."].each do |bad|
        expect_raises(ArgumentError) { client.{{name.id}}({:index => bad, :id => "1", :body => body}) }
        next if bad.nil? && {{ ["index", "create", "termvectors"].includes?(name) }}
        expect_raises(ArgumentError) { client.{{name.id}}({:index => "i", :id => bad, :body => body}) }
      end
      client.recorder.requests.should be_empty
    end
  {% end %}
end
