require "../support/fake_transport"

# Each call must raise ArgumentError without sending a request.
private macro it_rejects(call, key, values, base = nil)
  it {{ "#{call} rejects #{values} as #{key}" }} do
    {{ values }}.each do |value|
      arguments = {% if base %} {{ base }}.merge({ {{ key }} => value }) {% else %} { {{ key }} => value } {% end %}
      expect_raises(ArgumentError) { client.{{ call.id }}(arguments) }
    end
    client.recorder.requests.should be_empty
  end
end

describe "Path arguments (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it_rejects "async_search.get", :id, ["", " ", ".", ".."]
  it_rejects "async_search.delete", :id, ["", " ", ".", ".."]
  it_rejects "async_search.status", :id, ["", " ", ".", ".."]

  it_rejects "get", :id, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "get", :index, ["", " ", ".", ".."], {:id => "1"}
  it_rejects "delete", :id, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "exists", :id, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "get_source", :id, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "explain", :id, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "update", :id, ["", " ", ".", ".."], {:index => "i", :body => "{}"}
  it_rejects "index", :id, ["", " ", ".", ".."], {:index => "i", :body => "{}"}
  it_rejects "create", :id, ["", " ", ".", ".."], {:index => "i", :body => "{}"}
  it_rejects "termvectors", :id, [".", ".."], {:index => "i"}
  it_rejects "delete_script", :id, ["", " ", ".", ".."]
  it_rejects "eql.delete", :id, ["", " ", ".", ".."]

  it_rejects "search", :index, [".", "..", "a,.."]
  it_rejects "open_point_in_time", :index, [".", "..", "a,.."], {:keep_alive => "1m"}
  it_rejects "delete_by_query", :index, ["", ",", ".", ".."], {:body => "{}"}
  it_rejects "indices.delete", :index, ["", " ", ",", ".", "..", "a,.."]
  it_rejects "indices.delete", :index, [[] of String, ["a", ""], ["a", ".."]]
  it_rejects "indices.close", :index, ["", " ", ".", ".."]
  it_rejects "indices.clear_cache", :index, ["", " ", ".", ".."]
  it_rejects "indices.refresh", :index, [".", ".."]
  it_rejects "indices.delete_alias", :name, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "indices.delete_data_stream", :name, ["", " ", ".", ".."]
  it_rejects "indices.delete_template", :name, ["", " ", ".", ".."]
  it_rejects "indices.shrink", :target, ["", " ", ".", ".."], {:index => "i"}
  it_rejects "indices.rollover", :alias, ["", " ", ".", ".."]
  it_rejects "indices.rollover", :new_index, ["", " ", ".", ".."], {:alias => "logs"}

  it_rejects "indices.put_mapping", :index, [nil, "", " ", ",", ".", "..", "a,.."], {:body => "{}"}
  it_rejects "async_search.submit", :index, [".", "..", "a,.."]
  it_rejects "async_search.submit", :index, [["a", ".."], ["."]]
  it_rejects "cat.indices", :index, [".", "..", "a,.."]

  it_rejects "snapshot.delete", :snapshot, ["", " ", ".", ".."], {:repository => "r"}
  it_rejects "snapshot.delete", :repository, [nil, "", " ", ",", ".", ".."], {:snapshot => "s"}
  it_rejects "snapshot.delete_repository", :repository, ["", " ", ".", ".."]
  it_rejects "ingest.delete_pipeline", :id, ["", " ", ".", ".."]
  it_rejects "ilm.delete_lifecycle", :policy, ["", " ", ".", ".."]
  it_rejects "tasks.cancel", :task_id, [nil, "", " ", ".", ".."]
  it_rejects "nodes.reload_secure_settings", :node_id, [nil, "", " ", ".", ".."]
  it_rejects "ml.delete_expired_data", :job_id, [nil, "", " ", ".", ".."]

  it "encodes the names of rollover, shrink and termvectors" do
    client.indices.rollover({:alias => "logs/a", :new_index => "<logs-{now/d}-1>"})
    client.indices.shrink({:index => "a/b", :target => "c?d"})
    client.termvectors({:index => "i", :id => "a/b?c"})
    client.recorder.requests.map(&.path).should eq [
      "logs%2Fa/_rollover/%3Clogs-%7Bnow%2Fd%7D-1%3E",
      "a%2Fb/_shrink/c%3Fd",
      "i/_termvectors/a%2Fb%3Fc",
    ]
  end

  it "keeps wildcards, lists, date math and values that contain dots" do
    client.indices.delete({:index => "logs-*,.hidden,a..b"})
    client.indices.delete({:index => ["a", "b"]})
    client.search({:index => "*"})
    client.search({:index => "<logs-{now/d}>"})
    client.get({:index => "i", :id => "v1.2..3"})
    client.get({:index => "i", :id => "..."})
    client.recorder.requests.map(&.path).should eq [
      "logs-%2A,.hidden,a..b", "a,b", "%2A/_search", "%3Clogs-%7Bnow%2Fd%7D%3E/_search",
      "i/_doc/v1.2..3", "i/_doc/...",
    ]
  end

  it "still allows optional arguments to be left out" do
    client.index({:index => "i", :id => nil, :body => "{}"})
    client.indices.rollover({:alias => "logs"})
    client.indices.clear_cache
    client.tasks.cancel
    client.nodes.reload_secure_settings
    client.ml.delete_expired_data
    client.recorder.requests.map { |r| "#{r.method} #{r.path}" }.should eq [
      "POST i/_doc", "POST logs/_rollover", "POST _cache/clear", "POST _tasks/_cancel",
      "POST _nodes/reload_secure_settings", "DELETE _ml/_delete_expired_data",
    ]
  end
end
