require "./support/fake_transport"

describe "Search application APIs (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new
  path = "_application/search_application"

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "put sends the body with the create param" do
    client.search_application.put({:name => "app", :create => true, :body => {"indices" => ["idx"]}})
    r = client.recorder.last
    r.method.should eq "PUT"
    r.path.should eq "#{path}/app"
    r.params.should eq({"create" => "true"})
    r.body.should eq %({"indices":["idx"]})
  end

  it "get and delete use the application path" do
    client.search_application.get({:name => "app"})
    client.search_application.delete({:name => "app"})
    client.recorder.requests.map(&.method).should eq ["GET", "DELETE"]
    client.recorder.requests.map(&.path).should eq ["#{path}/app", "#{path}/app"]
    client.recorder.requests.map(&.body).should eq [nil, nil]
  end

  it "list sends q, from and size" do
    client.search_application.list({:q => "app*", :from => 1, :size => 2})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq path
    r.params.should eq({"q" => "app*", "from" => "1", "size" => "2"})
  end

  it "search posts params with typed_keys" do
    client.search_application.search({:name => "app", :typed_keys => true, :body => {"params" => {"q" => "a"}}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{path}/app/_search"
    r.params["typed_keys"].should eq "true"
    r.body.should eq %({"params":{"q":"a"}})
  end

  it "render_query posts without a body by default" do
    client.search_application.render_query({:name => "app"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{path}/app/_render_query"
    r.body.should be_nil
  end

  it "render_query sends the body when given one" do
    client.search_application.render_query({:name => "app", :body => {"params" => {"q" => "a"}}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{path}/app/_render_query"
    r.body.should eq %({"params":{"q":"a"}})
  end

  it "search without a body sends no body" do
    client.search_application.search({:name => "app"})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "#{path}/app/_search"
    r.body.should be_nil
  end

  it "encodes the name, and rejects missing or unsafe arguments without a request" do
    client.search_application.get({:name => "a/b?c"})
    client.recorder.last.path.should eq "#{path}/a%2Fb%3Fc"
    client.recorder.requests.clear

    expect_raises(ArgumentError) { client.search_application.put({:name => "app"}) }
    expect_raises(ArgumentError) { client.search_application.get }
    expect_raises(ArgumentError) { client.search_application.delete({:name => ".."}) }
    expect_raises(ArgumentError) { client.search_application.search({:name => ""}) }
    expect_raises(ArgumentError) { client.search_application.render_query }
    expect_raises(ArgumentError) { client.search_application.list({:bogus => "x"}) }
    client.recorder.requests.should be_empty
  end
end
