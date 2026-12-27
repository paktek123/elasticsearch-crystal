require "../../spec_helper"

describe "Typed responses: async_search and search_template" do
  client = Elasticsearch::Test.client
  query = {"query" => {"match_all" => {} of String => String}}

  it "parses async_search and search_template responses" do
    client.index({:index => "async_typed_test", :type => "_doc", :id => "1", :body => {"title" => "test"}, :refresh => true})

    submitted = client.async_search.submit_as(JSON::Any, {
      :index => "async_typed_test", :body => query, :wait_for_completion_timeout => "10s", :keep_on_completion => true,
    })
    id = submitted.id.not_nil!
    client.async_search.status_as({:id => id}).completion_status.should eq 200
    result = client.async_search.get_as(JSON::Any, {:id => id})
    result.is_running.should be_false
    result.response.hits.hits.first.source.not_nil!["title"].as_s.should eq "test"
    client.async_search.delete({:id => id})

    templated = client.search_template_as(JSON::Any, {
      :index => "async_typed_test", :body => {"source" => query, "params" => {} of String => String},
    })
    templated.hits.hits.size.should eq 1
  end
end
