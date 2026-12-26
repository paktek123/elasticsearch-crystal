require "../support/fake_transport"

describe "Indices APIs with an optional :index or :name (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "get_settings" do
    client.indices.get_settings
    client.indices.get_settings({:name => "index.number_of_replicas"})
    client.indices.get_settings({:index => "i"})
    client.indices.get_settings({:index => "i", :name => "n"})
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [
      {"GET", "_settings"}, {"GET", "_settings/index.number_of_replicas"},
      {"GET", "i/_settings"}, {"GET", "i/_settings/n"},
    ]
  end

  it "put_settings" do
    client.indices.put_settings({:body => {"index" => {"number_of_replicas" => 0}}})
    client.indices.put_settings({:index => "i", :body => {"index" => {"number_of_replicas" => 0}}})
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"PUT", "_settings"}, {"PUT", "i/_settings"}]
  end

  {% for api, spec in {
                        stats: {"GET", "_stats"}, segments: {"GET", "_segments"}, recovery: {"GET", "_recovery"},
                        shard_stores: {"GET", "_shard_stores"}, refresh: {"POST", "_refresh"},
                        flush: {"POST", "_flush"}, forcemerge: {"POST", "_forcemerge"},
                      } %}
    it {{ api.stringify }} do
      client.indices.{{ api.id }}
      client.indices.{{ api.id }}({:index => "i"})
      client.recorder.requests.map { |r| {r.method, r.path} }.should eq [
        { {{ spec[0] }}, {{ spec[1] }} }, { {{ spec[0] }}, "i/" + {{ spec[1] }} },
      ]
    end
  {% end %}

  it "flush and forcemerge with a list of indices" do
    client.indices.flush({:index => ["a", "b"]})
    client.indices.forcemerge({:index => ["a", "b"]})
    client.recorder.requests.map(&.path).should eq ["a,b/_flush", "a,b/_forcemerge"]
  end

  it "get_alias" do
    client.indices.get_alias
    client.indices.get_alias({:name => "a"})
    client.indices.get_alias({:index => "i"})
    client.indices.get_alias({:index => "i", :name => "a"})
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [
      {"GET", "_alias"}, {"GET", "_alias/a"}, {"GET", "i/_alias"}, {"GET", "i/_alias/a"},
    ]
  end

  it "exists_alias" do
    client.indices.exists_alias({:name => "a"})
    client.indices.exists_alias({:index => "i", :name => "a"})
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"HEAD", "_alias/a"}, {"HEAD", "i/_alias/a"}]
  end

  it "get_template" do
    client.indices.get_template
    client.indices.get_template({:name => "t"})
    client.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"GET", "_template"}, {"GET", "_template/t"}]
  end
end
