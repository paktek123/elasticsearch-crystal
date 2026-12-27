require "../support/fake_transport"

describe "ML calendar request construction (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  # {description, call, method, path, params, body}
  [
    {"puts a calendar without a body", -> { client.ml.put_calendar({:calendar_id => "c1"}) },
     "PUT", "_ml/calendars/c1", {} of String => String, nil},
    {"puts a calendar with a body", -> { client.ml.put_calendar({:calendar_id => "c1", :body => {"description" => "d"}}) },
     "PUT", "_ml/calendars/c1", {} of String => String, %({"description":"d"})},
    {"gets all calendars", -> { client.ml.get_calendars },
     "GET", "_ml/calendars", {} of String => String, nil},
    {"gets one calendar with paging", -> { client.ml.get_calendars({:calendar_id => "c1", :from => 1, :size => 2}) },
     "GET", "_ml/calendars/c1", {"from" => "1", "size" => "2"}, nil},
    {"gets calendars with POST when a body is given", -> { client.ml.get_calendars({:body => {"page" => {"size" => 1}}}) },
     "POST", "_ml/calendars", {} of String => String, %({"page":{"size":1}})},
    {"deletes a calendar", -> { client.ml.delete_calendar({:calendar_id => "c1"}) },
     "DELETE", "_ml/calendars/c1", {} of String => String, nil},
    {"adds a job", -> { client.ml.put_calendar_job({:calendar_id => "c1", :job_id => "j1"}) },
     "PUT", "_ml/calendars/c1/jobs/j1", {} of String => String, nil},
    {"removes a list of jobs", -> { client.ml.delete_calendar_job({:calendar_id => "c1", :job_id => ["j1", "j2"]}) },
     "DELETE", "_ml/calendars/c1/jobs/j1,j2", {} of String => String, nil},
    {"posts events", -> { client.ml.post_calendar_events({:calendar_id => "c1", :body => {"events" => [] of String}}) },
     "POST", "_ml/calendars/c1/events", {} of String => String, %({"events":[]})},
    {"gets events", -> { client.ml.get_calendar_events({:calendar_id => "c1"}) },
     "GET", "_ml/calendars/c1/events", {} of String => String, nil},
    {"gets events with filters",
     -> { client.ml.get_calendar_events({:calendar_id => "_all", :end => "2", :from => 1, :job_id => "j1", :size => 2, :start => "1"}) },
     "GET", "_ml/calendars/_all/events", {"end" => "2", "from" => "1", "job_id" => "j1", "size" => "2", "start" => "1"}, nil},
    {"deletes an event", -> { client.ml.delete_calendar_event({:calendar_id => "c1", :event_id => "e1"}) },
     "DELETE", "_ml/calendars/c1/events/e1", {} of String => String, nil},
    {"percent-encodes path ids", -> { client.ml.delete_calendar_event({:calendar_id => "a/b", :event_id => "c?d#"}) },
     "DELETE", "_ml/calendars/a%2Fb/events/c%3Fd%23", {} of String => String, nil},
    {"percent-encodes job ids", -> { client.ml.put_calendar_job({:calendar_id => "a b", :job_id => "x/y"}) },
     "PUT", "_ml/calendars/a%20b/jobs/x%2Fy", {} of String => String, nil},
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
      -> { client.ml.put_calendar },
      -> { client.ml.delete_calendar({:calendar_id => ".."}) },
      -> { client.ml.get_calendars({:calendar_id => ""}) },
      -> { client.ml.put_calendar_job({:calendar_id => "c1"}) },
      -> { client.ml.put_calendar_job({:job_id => "j1"}) },
      -> { client.ml.delete_calendar_job({:calendar_id => "c1", :job_id => "."}) },
      -> { client.ml.delete_calendar_job({:job_id => "j1"}) },
      -> { client.ml.post_calendar_events({:calendar_id => "c1"}) },
      -> { client.ml.post_calendar_events({:body => {"events" => [] of String}}) },
      -> { client.ml.get_calendar_events },
      -> { client.ml.delete_calendar_event({:calendar_id => "c1"}) },
      -> { client.ml.delete_calendar_event({:event_id => "e1"}) },
    ].each do |call|
      expect_raises(ArgumentError) { call.call }
    end
    client.recorder.requests.should be_empty
  end
end
