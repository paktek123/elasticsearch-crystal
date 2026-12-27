require "../support/fake_transport"

describe "ML filter and maintenance request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  # {description, call, method, path, params, body}
  [
    {"puts a filter", -> { client.ml.put_filter({:filter_id => "f1", :body => {"items" => ["a"]}}) },
     "PUT", "_ml/filters/f1", {} of String => String, %({"items":["a"]})},
    {"gets all filters", -> { client.ml.get_filters },
     "GET", "_ml/filters", {} of String => String, nil},
    {"gets one filter with paging", -> { client.ml.get_filters({:filter_id => "f1", :from => 1, :size => 2}) },
     "GET", "_ml/filters/f1", {"from" => "1", "size" => "2"}, nil},
    {"updates a filter", -> { client.ml.update_filter({:filter_id => "f1", :body => {"add_items" => ["b"]}}) },
     "POST", "_ml/filters/f1/_update", {} of String => String, %({"add_items":["b"]})},
    {"deletes a filter", -> { client.ml.delete_filter({:filter_id => "f1"}) },
     "DELETE", "_ml/filters/f1", {} of String => String, nil},
    {"deletes expired data", -> { client.ml.delete_expired_data },
     "DELETE", "_ml/_delete_expired_data", {} of String => String, nil},
    {"deletes expired data of a job",
     -> { client.ml.delete_expired_data({:job_id => "j1", :requests_per_second => 10, :timeout => "1h"}) },
     "DELETE", "_ml/_delete_expired_data/j1", {"requests_per_second" => "10", "timeout" => "1h"}, nil},
    {"deletes expired data with a body", -> { client.ml.delete_expired_data({:body => {"timeout" => "1h"}}) },
     "DELETE", "_ml/_delete_expired_data", {} of String => String, %({"timeout":"1h"})},
    {"sets upgrade mode", -> { client.ml.set_upgrade_mode({:enabled => true, :timeout => "1m"}) },
     "POST", "_ml/set_upgrade_mode", {"enabled" => "true", "timeout" => "1m"}, nil},
    {"gets memory stats of all nodes", -> { client.ml.get_memory_stats },
     "GET", "_ml/memory/_stats", {} of String => String, nil},
    {"gets memory stats of a node",
     -> { client.ml.get_memory_stats({:node_id => "n1", :master_timeout => "1s", :timeout => "2s"}) },
     "GET", "_ml/memory/n1/_stats", {"master_timeout" => "1s", "timeout" => "2s"}, nil},
    {"percent-encodes filter ids", -> { client.ml.delete_filter({:filter_id => "a/b?c#"}) },
     "DELETE", "_ml/filters/a%2Fb%3Fc%23", {} of String => String, nil},
    {"percent-encodes job ids", -> { client.ml.delete_expired_data({:job_id => "a/b"}) },
     "DELETE", "_ml/_delete_expired_data/a%2Fb", {} of String => String, nil},
    {"percent-encodes node ids", -> { client.ml.get_memory_stats({:node_id => "a b/c"}) },
     "GET", "_ml/memory/a%20b%2Fc/_stats", {} of String => String, nil},
  ].each do |(description, call, method, path, params, body)|
    it description do
      call.call
      r = client.recorder.last
      r.method.should eq method
      r.path.should eq path
      r.params.should eq params
      r.body.should eq body
    end
  end

  it "rejects missing, blank and dot-segment ids, and a missing body" do
    [
      -> { client.ml.put_filter({:body => {"items" => ["a"]}}) },
      -> { client.ml.put_filter({:filter_id => "f1"}) },
      -> { client.ml.update_filter({:body => {"description" => "d"}}) },
      -> { client.ml.update_filter({:filter_id => "f1"}) },
      -> { client.ml.delete_filter },
      -> { client.ml.delete_filter({:filter_id => ".."}) },
      -> { client.ml.get_filters({:filter_id => ""}) },
      -> { client.ml.delete_expired_data({:job_id => ""}) },
      -> { client.ml.get_memory_stats({:node_id => "."}) },
    ].each do |call|
      expect_raises(ArgumentError) { call.call }
    end
    client.recorder.requests.should be_empty
  end
end
