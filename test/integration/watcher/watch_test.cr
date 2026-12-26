require "../../spec_helper"

describe "Watcher: watches" do
  client = Elasticsearch::Test.client
  watch_id = "es_crystal_test_watch"

  # Watcher is not covered by the basic license, so this only runs against a cluster
  # that is known to have a trial or paid license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts, gets, executes and deletes a watch" do
      watch = {
        "trigger" => {"schedule" => {"interval" => "1h"}},
        "input"   => {"simple" => {"message" => "hello"}},
        "actions" => {"log" => {"logging" => {"text" => "{{ctx.payload.message}}"}}},
      }

      begin
        client.watcher.put_watch({:id => watch_id, :body => watch}).as(JSON::Any)["_id"].as_s.should eq watch_id
        client.watcher.get_watch({:id => watch_id}).as(JSON::Any)["found"].as_bool.should be_true

        executed = client.watcher.execute_watch({:id => watch_id}).as(JSON::Any)
        executed["watch_record"]["watch_id"].as_s.should eq watch_id

        deactivated = client.watcher.deactivate_watch({:watch_id => watch_id}).as(JSON::Any)
        deactivated["status"]["state"]["active"].as_bool.should be_false
        activated = client.watcher.activate_watch({:watch_id => watch_id}).as(JSON::Any)
        activated["status"]["state"]["active"].as_bool.should be_true
        acked = client.watcher.ack_watch({:watch_id => watch_id, :action_id => "log"}).as(JSON::Any)
        acked["status"]["actions"].as_h.has_key?("log").should be_true

        found = client.watcher.query_watches({:body => {"size" => 100}}).as(JSON::Any)
        found["watches"].as_a.map(&.["_id"].as_s).should contain watch_id

        client.watcher.delete_watch({:id => watch_id}).as(JSON::Any)["found"].as_bool.should be_true
      ensure
        client.watcher.delete_watch({:id => watch_id, :ignore => 404})
      end
    end
  else
    pending "puts, gets, executes and deletes a watch (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
