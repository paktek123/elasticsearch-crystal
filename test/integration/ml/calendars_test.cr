require "../../spec_helper"

describe "ML: calendars" do
  client = Elasticsearch::Test.client
  calendar_id = "es_crystal_test_calendar"

  # Machine learning is not covered by the basic license, so this only runs against a
  # cluster that is known to have a trial or paid license.
  if ENV["ES_TEST_TRIAL"]? == "1"
    it "puts a calendar, adds and lists an event, and deletes both" do
      events = {"events" => [{"description" => "maintenance", "start_time" => 1_800_000_000_000_i64, "end_time" => 1_800_003_600_000_i64}]}

      begin
        client.ml.put_calendar({:calendar_id => calendar_id}).as(JSON::Any)["calendar_id"].as_s.should eq calendar_id
        client.ml.get_calendars({:calendar_id => calendar_id}).as(JSON::Any)["calendars"][0]["calendar_id"].as_s.should eq calendar_id
        posted = client.ml.post_calendar_events({:calendar_id => calendar_id, :body => events}).as(JSON::Any)
        posted["events"][0]["description"].as_s.should eq "maintenance"

        listed = client.ml.get_calendar_events({:calendar_id => calendar_id}).as(JSON::Any)["events"].as_a
        listed.size.should eq 1
        event_id = listed[0]["event_id"].as_s

        client.ml.delete_calendar_event({:calendar_id => calendar_id, :event_id => event_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        client.ml.delete_calendar({:calendar_id => calendar_id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
      ensure
        client.ml.delete_calendar({:calendar_id => calendar_id, :ignore => [403, 404]})
      end
    end

    it "adds a list of jobs to a calendar and removes them" do
      calendar = "es_crystal_test_calendar_jobs"
      job_ids = ["es_crystal_test_calendar_job_a", "es_crystal_test_calendar_job_b"]
      job = {
        "analysis_config"  => {"bucket_span" => "15m", "detectors" => [{"function" => "count"}]},
        "data_description" => {"time_field" => "timestamp"},
      }

      begin
        job_ids.each { |id| client.ml.put_job({:job_id => id, :body => job}) }
        client.ml.put_calendar({:calendar_id => calendar})

        added = client.ml.put_calendar_job({:calendar_id => calendar, :job_id => job_ids}).as(JSON::Any)
        added["job_ids"].as_a.map(&.as_s).sort.should eq job_ids

        removed = client.ml.delete_calendar_job({:calendar_id => calendar, :job_id => job_ids}).as(JSON::Any)
        removed["job_ids"].as_a.should be_empty
      ensure
        client.ml.delete_calendar({:calendar_id => calendar, :ignore => [403, 404]})
        job_ids.each { |id| client.ml.delete_job({:job_id => id, :force => true, :ignore => [403, 404]}) }
      end
    end
  else
    pending "adds a list of jobs to a calendar and removes them (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
    pending "puts a calendar, adds and lists an event, and deletes both (needs a trial or paid license; set ES_TEST_TRIAL=1)" { }
  end
end
