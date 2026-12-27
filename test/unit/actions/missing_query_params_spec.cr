require "../support/fake_transport"

describe "Query params added for #280 (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "async_search.get sends return_intermediate_results" do
    client.async_search.get({:id => "abc", :return_intermediate_results => true})
    r = client.recorder.last
    r.path.should eq "_async_search/abc"
    r.params.should eq({"return_intermediate_results" => "true"})
  end

  it "reindex_rethrottle sends group_by" do
    client.reindex_rethrottle({:task_id => "node:1", :requests_per_second => "-1", :group_by => "none"})
    r = client.recorder.last
    r.path.should eq "_reindex/node%3A1/_rethrottle"
    r.params.should eq({"requests_per_second" => "-1", "group_by" => "none"})
  end

  it "ilm.explain_lifecycle sends expand_wildcards" do
    client.ilm.explain_lifecycle({:index => "logs-*", :expand_wildcards => "open"})
    client.recorder.last.params.should eq({"expand_wildcards" => "open"})
  end

  it "search_template sends ignore_throttled" do
    client.search_template({:index => "i", :body => {"id" => "t"}, :ignore_throttled => false})
    r = client.recorder.last
    r.path.should eq "i/_search/template"
    r.params.should eq({"ignore_throttled" => "false"})
  end
end
