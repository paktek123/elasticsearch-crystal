require "../support/fake_transport"

# Watcher request construction: method, path, query params and body, no cluster needed.
describe "Watcher (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_watch sends PUT with the watch as body and the query params" do
    client.watcher.put_watch({:id => "w1", :body => {"trigger" => {"schedule" => {"interval" => "1h"}}},
                              :active => false, :if_primary_term => 1, :if_seq_no => 2, :version => 3})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/w1"
    r.params.should eq({"active" => "false", "if_primary_term" => "1", "if_seq_no" => "2", "version" => "3"})
    r.body.should eq %({"trigger":{"schedule":{"interval":"1h"}}})
  end

  it "get_watch sends GET without params or body" do
    client.watcher.get_watch({:id => "w1"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_watcher/watch/w1"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "delete_watch sends DELETE without params or body" do
    client.watcher.delete_watch({:id => "w1"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_watcher/watch/w1"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "execute_watch with :id sends the body and :debug" do
    client.watcher.execute_watch({:id => "w1", :body => {"record_execution" => true}, :debug => true})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/w1/_execute"
    r.params.should eq({"debug" => "true"})
    r.body.should eq %({"record_execution":true})
    r.retry.should be_false
  end

  it "execute_watch without :id or :body executes an inline watch path" do
    client.watcher.execute_watch
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/_execute"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "percent-encodes the watch id in the path" do
    client.watcher.get_watch({:id => "a/b?c"})
    client.recorder.last.path.should eq "_watcher/watch/a%2Fb%3Fc"
    client.watcher.execute_watch({:id => "a/b"})
    client.recorder.last.path.should eq "_watcher/watch/a%2Fb/_execute"
    expect_raises(ArgumentError) { client.watcher.delete_watch({:id => ".."}) }
  end

  it "raises on missing required arguments without sending a request" do
    expect_raises(ArgumentError) { client.watcher.put_watch({:body => "{}"}) }
    expect_raises(ArgumentError) { client.watcher.put_watch({:id => "w1"}) }
    expect_raises(ArgumentError) { client.watcher.get_watch }
    expect_raises(ArgumentError) { client.watcher.delete_watch }
    client.recorder.requests.empty?.should be_true
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.watcher.get_watch({:id => "w1", :version => 1}) }
    expect_raises(ArgumentError) { client.watcher.delete_watch({:id => "w1", :force => true}) }
    expect_raises(ArgumentError) { client.watcher.execute_watch({:active => true}) }
  end

  it "rejects a blank or nil id without sending a request" do
    ["", " ", nil].each do |id|
      expect_raises(ArgumentError) { client.watcher.get_watch({:id => id}) }
      expect_raises(ArgumentError) { client.watcher.delete_watch({:id => id}) }
      expect_raises(ArgumentError) { client.watcher.put_watch({:id => id, :body => "{}"}) }
      expect_raises(ArgumentError) { client.watcher.execute_watch({:id => id}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "leaves the caller's hash unchanged, so it can be reused" do
    args = {:id => "w1", :body => {"record_execution" => true}}
    2.times do
      client.watcher.put_watch(args)
      client.recorder.last.path.should eq "_watcher/watch/w1"
      client.watcher.execute_watch(args)
      client.recorder.last.path.should eq "_watcher/watch/w1/_execute"
      client.recorder.last.body.should eq %({"record_execution":true})
    end

    id_only = {:id => "w1"}
    2.times do
      client.watcher.get_watch(id_only)
      client.watcher.delete_watch(id_only)
      client.recorder.last.path.should eq "_watcher/watch/w1"
    end

    args.should eq({:id => "w1", :body => {"record_execution" => true}})
    id_only.should eq({:id => "w1"})
  end

  it "ack_watch sends PUT with no, one or several action ids" do
    client.watcher.ack_watch({:watch_id => "w1"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/w1/_ack"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.watcher.ack_watch({:watch_id => "w1", :action_id => "log"})
    client.recorder.last.path.should eq "_watcher/watch/w1/_ack/log"
    client.watcher.ack_watch({:watch_id => "w1", :action_id => ["log", "a/b"]})
    client.recorder.last.path.should eq "_watcher/watch/w1/_ack/log,a%2Fb"
  end

  it "activate_watch and deactivate_watch send PUT without params or body" do
    client.watcher.activate_watch({:watch_id => "w1"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/w1/_activate"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.watcher.deactivate_watch({:watch_id => "a/b"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_watcher/watch/a%2Fb/_deactivate"
    r.params.empty?.should be_true
    r.body.should be_nil
  end

  it "query_watches sends POST with an optional body" do
    client.watcher.query_watches
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_watcher/_query/watches"
    r.params.empty?.should be_true
    r.body.should be_nil

    client.watcher.query_watches({:body => {"size" => 1}})
    client.recorder.last.body.should eq %({"size":1})
  end

  it "raises on missing or blank watch and action ids without sending a request" do
    expect_raises(ArgumentError) { client.watcher.ack_watch }
    expect_raises(ArgumentError) { client.watcher.activate_watch }
    expect_raises(ArgumentError) { client.watcher.deactivate_watch }
    ["", "..", nil].each do |id|
      expect_raises(ArgumentError) { client.watcher.ack_watch({:watch_id => id}) }
      expect_raises(ArgumentError) { client.watcher.ack_watch({:watch_id => "w1", :action_id => id}) }
      expect_raises(ArgumentError) { client.watcher.activate_watch({:watch_id => id}) }
      expect_raises(ArgumentError) { client.watcher.deactivate_watch({:watch_id => id}) }
    end
    client.recorder.requests.empty?.should be_true
  end
end
