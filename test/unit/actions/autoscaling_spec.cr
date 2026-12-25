require "../support/fake_transport"

# Autoscaling request construction: method, path, query params and body, no cluster needed.
describe "Autoscaling (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put_autoscaling_policy sends PUT with the policy as body" do
    client.autoscaling.put_autoscaling_policy({:name => "p1", :body => {"roles" => ["data_hot"]},
                                               :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "_autoscaling/policy/p1"
    r.params.should eq({"master_timeout" => "5s", "timeout" => "10s"})
    r.body.should eq %({"roles":["data_hot"]})
  end

  it "get_autoscaling_policy sends GET" do
    client.autoscaling.get_autoscaling_policy({:name => "p1", :master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_autoscaling/policy/p1"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil
  end

  it "delete_autoscaling_policy sends DELETE" do
    client.autoscaling.delete_autoscaling_policy({:name => "p1", :master_timeout => "5s", :timeout => "10s"})
    r = client.recorder.last
    r.method.should eq "DELETE"
    r.path.should eq "_autoscaling/policy/p1"
    r.params.should eq({"master_timeout" => "5s", "timeout" => "10s"})
    r.body.should be_nil
  end

  it "get_autoscaling_capacity sends GET, with or without arguments" do
    client.autoscaling.get_autoscaling_capacity({:master_timeout => "5s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_autoscaling/capacity"
    r.params.should eq({"master_timeout" => "5s"})
    r.body.should be_nil

    client.autoscaling.get_autoscaling_capacity
    client.recorder.last.params.empty?.should be_true
  end

  it "requires :name, and :body for put_autoscaling_policy" do
    expect_raises(ArgumentError) { client.autoscaling.put_autoscaling_policy({:body => "{}"}) }
    expect_raises(ArgumentError) { client.autoscaling.put_autoscaling_policy({:name => "p1"}) }
    expect_raises(ArgumentError) { client.autoscaling.get_autoscaling_policy }
    expect_raises(ArgumentError) { client.autoscaling.delete_autoscaling_policy }
    expect_raises(ArgumentError) { client.autoscaling.delete_autoscaling_policy({:name => ""}) }
    client.recorder.requests.empty?.should be_true
  end

  it "percent-encodes the policy name and rejects '..'" do
    client.autoscaling.get_autoscaling_policy({:name => "a/b?c"})
    client.recorder.last.path.should eq "_autoscaling/policy/a%2Fb%3Fc"
    expect_raises(ArgumentError) { client.autoscaling.delete_autoscaling_policy({:name => ".."}) }
  end

  it "delete_autoscaling_policy rejects wildcards, lists, _all and blank names" do
    ["*", "p*", "p1,p2", "_all", "  "].each do |name|
      expect_raises(ArgumentError) { client.autoscaling.delete_autoscaling_policy({:name => name}) }
    end
    client.recorder.requests.empty?.should be_true
  end

  it "rejects a nil :body for put_autoscaling_policy and a nil :name" do
    expect_raises(ArgumentError) { client.autoscaling.put_autoscaling_policy({:name => "p1", :body => nil}) }
    expect_raises(ArgumentError) { client.autoscaling.put_autoscaling_policy({:name => nil, :body => "{}"}) }
    expect_raises(ArgumentError) { client.autoscaling.get_autoscaling_policy({:name => nil}) }
    expect_raises(ArgumentError) { client.autoscaling.delete_autoscaling_policy({:name => nil}) }
    client.recorder.requests.empty?.should be_true
  end

  it "accepts a Symbol policy name" do
    client.autoscaling.put_autoscaling_policy({:name => :p1, :body => "{}"})
    client.autoscaling.get_autoscaling_policy({:name => :p1})
    client.autoscaling.delete_autoscaling_policy({:name => :p1})
    client.recorder.requests.map(&.path).should eq ["_autoscaling/policy/p1"] * 3
  end

  it "does not modify the caller's arguments" do
    args = {:name => "p1", :body => "{}", :master_timeout => "1s"}
    original = args.dup
    client.autoscaling.put_autoscaling_policy(args)
    args.should eq original
  end

  it "rejects query params the spec does not define" do
    expect_raises(ArgumentError) { client.autoscaling.get_autoscaling_policy({:name => "p1", :timeout => "1s"}) }
    expect_raises(ArgumentError) { client.autoscaling.get_autoscaling_capacity({:timeout => "1s"}) }
  end
end
