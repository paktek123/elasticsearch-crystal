require "../support/fake_transport"

describe "create (fake transport)" do
  fake = Elasticsearch::Test::FakeClient.new
  body = {"a" => "b"}

  before_each do
    fake.recorder.requests.clear
    fake.recorder.respond_with
  end

  it "uses PUT <index>/_create/<id> and ignores a given :type" do
    fake.create({:index => "i", :id => "1", :body => body})
    fake.create({:index => "i", :type => "t", :id => "1", :body => body})
    fake.recorder.requests.map { |r| {r.method, r.path, r.body} }.should eq [{"PUT", "i/_create/1", %({"a":"b"})}] * 2
    fake.recorder.last.params.should be_empty
  end

  it "uses POST <index>/_doc without :id, or with a nil :id" do
    fake.create({:index => "i", :body => body})
    fake.create({:index => "i", :id => nil, :body => body})
    fake.recorder.requests.map { |r| {r.method, r.path} }.should eq [{"POST", "i/_doc"}] * 2
  end

  it "escapes the index and id" do
    fake.create({:index => "my index", :id => "a/b", :body => body})
    fake.recorder.last.path.should eq "my%20index/_create/a%2Fb"
  end

  it "accepts :op_type create without sending it, and rejects other values" do
    args = {:index => "i", :id => "1", :body => body, :op_type => "create"}
    fake.create(args)
    fake.recorder.last.params.should be_empty
    args[:op_type].should eq "create"
    expect_raises(ArgumentError, "op_type") { fake.create({:index => "i", :id => "1", :body => body, :op_type => "index"}) }
    fake.recorder.requests.size.should eq 1
  end

  it "raises ArgumentError without :index or :body" do
    expect_raises(ArgumentError) { fake.create({:index => "i", :id => "1"}) }
    expect_raises(ArgumentError) { fake.create({:id => "1", :body => body}) }
    fake.recorder.requests.should be_empty
  end
end
