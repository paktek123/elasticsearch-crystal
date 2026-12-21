require "../support/fake_transport"

# SQL request construction and argument validation. No cluster is needed.
describe "SQL (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  it "query uses POST _sql, passes format as a param and the query as body" do
    client.sql.query({:format => "csv", :body => {"query" => "SELECT 1"}})
    r = client.recorder.last
    r.method.should eq "POST"
    r.path.should eq "_sql"
    r.params["format"].should eq "csv"
    r.body.should eq %({"query":"SELECT 1"})
  end

  it "rejects an empty id, . and .. on the async actions" do
    ["", ".", ".."].each do |id|
      expect_raises(ArgumentError) { client.sql.get_async({:id => id}) }
      expect_raises(ArgumentError) { client.sql.get_async_status({:id => id}) }
      expect_raises(ArgumentError) { client.sql.delete_async({:id => id}) }
    end
  end

  it "get_async accepts format and rejects keep_on_completion" do
    client.sql.get_async({:id => "abc", :format => "csv", :delimiter => ";", :keep_alive => "1d", :wait_for_completion_timeout => "1s"})
    r = client.recorder.last
    r.method.should eq "GET"
    r.path.should eq "_sql/async/abc"
    r.params["format"].should eq "csv"
    expect_raises(ArgumentError) { client.sql.get_async({:id => "abc", :keep_on_completion => true}) }
  end

  it "percent-encodes the async id in the path" do
    client.sql.get_async({:id => "x/../y?z#w&v"})
    client.recorder.last.path.should eq "_sql/async/x%2F..%2Fy%3Fz%23w%26v"
    client.sql.get_async_status({:id => "a/b"})
    client.recorder.last.path.should eq "_sql/async/status/a%2Fb"
    client.sql.delete_async({:id => "a/b"})
    client.recorder.last.method.should eq "DELETE"
    client.recorder.last.path.should eq "_sql/async/delete/a%2Fb"
  end

  it "raises on a missing body, a missing id and unknown params" do
    expect_raises(ArgumentError) { client.sql.query }
    expect_raises(ArgumentError) { client.sql.query({:foo => "bar", :body => {"query" => "SELECT 1"}}) }
    expect_raises(ArgumentError) { client.sql.get_async }
    expect_raises(ArgumentError) { client.sql.get_async_status }
    expect_raises(ArgumentError) { client.sql.delete_async }
  end
end
