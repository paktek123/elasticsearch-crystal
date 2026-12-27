require "../../spec_helper"

describe "ML: filters and memory stats" do
  client = Elasticsearch::Test.client
  filter_id = "es_crystal_test_filter"

  # Machine learning is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or paid license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts, gets, updates and deletes a filter and gets memory stats" do
      begin
        client.ml.put_filter({:filter_id => filter_id, :body => {"items" => ["a.example"]}}).as(JSON::Any)["filter_id"].as_s.should eq filter_id
        client.ml.get_filters({:filter_id => filter_id}).as(JSON::Any)["filters"][0]["filter_id"].as_s.should eq filter_id
        updated = client.ml.update_filter({:filter_id => filter_id, :body => {"add_items" => ["b.example"]}}).as(JSON::Any)
        updated["items"].as_a.map(&.as_s).should contain "b.example"
        client.ml.get_memory_stats.as(JSON::Any)["nodes"].as_h.should_not be_empty
        client.ml.delete_filter({:filter_id => filter_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_filter({:filter_id => filter_id, :ignore => [403, 404]})
      end
    end
  else
    pending "puts, gets, updates and deletes a filter and gets memory stats (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
