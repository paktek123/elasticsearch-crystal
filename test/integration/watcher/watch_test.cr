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

        client.watcher.delete_watch({:id => watch_id}).as(JSON::Any)["found"].as_bool.should be_true
      ensure
        client.watcher.delete_watch({:id => watch_id, :ignore => 404})
      end
    end
  else
    pending "puts, gets, executes and deletes a watch (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
