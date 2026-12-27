require "../../spec_helper"

describe "Watcher: service" do
  client = Elasticsearch::Test.client

  # Watcher is not covered by the basic license, so this only runs against a cluster
  # that is known to have a trial or paid license. The service is never stopped here.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "gets the statistics" do
      stats = client.watcher.stats.as(JSON::Any)
      stats["manually_stopped"].as_bool.should be_false
      stats["stats"].as_a.empty?.should be_false

      current = client.watcher.stats({:metric => "current_watches"}).as(JSON::Any)
      current["stats"].as_a.empty?.should be_false
    end

    it "gets the settings" do
      client.watcher.get_settings.as(JSON::Any).as_h.should_not be_nil
    end
  else
    pending "gets the statistics and settings (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
