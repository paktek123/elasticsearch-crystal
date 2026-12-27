require "../spec_helper_base"

describe "Array query parameters" do
  targets = [] of String
  server = HTTP::Server.new do |ctx|
    targets << ctx.request.resource
    ctx.response.content_type = "application/json"
    ctx.response.print "{}" unless ctx.request.method == "HEAD"
  end
  address = server.bind_tcp "127.0.0.1", 0
  spawn { server.listen }
  client = Elasticsearch::API::Client.new({:host => "127.0.0.1", :port => address.port})

  before_each { targets.clear }
  after_all do
    client.close
    server.close
  end

  it "are sent comma-separated" do
    client.indices.get({:index => "a", :expand_wildcards => ["open", "closed"]})
    client.get({:index => "a", :id => "1", :stored_fields => ["x", "y"]})
    targets.should eq ["/a?expand_wildcards=open%2Cclosed", "/a/_doc/1?stored_fields=x%2Cy"]
  end

  it "are sent comma-separated on POST" do
    client.perform_request("POST", "a/_refresh", {"expand_wildcards" => ["open", "closed"]})
    targets.should eq ["/a/_refresh?expand_wildcards=open%2Cclosed"]
  end

  it "send JSON::Any values and elements as plain text" do
    client.indices.get({:index => "a", :expand_wildcards => [JSON::Any.new("open"), JSON::Any.new("closed")]})
    client.indices.get({:index => "a", :expand_wildcards => JSON.parse(%(["open", "closed"]))})
    targets.should eq ["/a?expand_wildcards=open%2Cclosed"] * 2
  end

  it "repeats `[]` parameters once per value" do
    client.prometheus.series({:"match[]" => ["up", "down"]})
    targets.first.should end_with("match%5B%5D=up&match%5B%5D=down")
  end

  it "leaves lists that a method already joins as they are" do
    client.search({:index => "a", :expand_wildcards => "open,closed"})
    client.search({:index => "a", :stored_fields => ["x", "y"]})
    targets.map { |t| URI.parse(t).query_params }.map { |q| q["expand_wildcards"]? || q["stored_fields"] }
      .should eq ["open,closed", "x,y"]
  end

  it "validates list arguments of tasks.cancel" do
    [[] of String, [""], [" "], ["a", ""], [","]].each do |value|
      expect_raises(ArgumentError, "actions") { client.tasks.cancel({:actions => value}) }
      expect_raises(ArgumentError, "nodes") { client.tasks.cancel({:nodes => value}) }
    end
    targets.should be_empty
  end

  it "sends list arguments of tasks.cancel comma-separated" do
    client.tasks.cancel({:actions => ["a", "b"], :nodes => ["n1"]})
    query = URI.parse(targets.first).query_params
    {query["actions"], query["nodes"]}.should eq({"a,b", "n1"})
  end

  it "leaves String, number and Bool values as they are" do
    client.search({:index => "a", :q => "x y", :size => 2, :explain => true})
    query = URI.parse(targets.first).query_params
    {query["q"], query["size"], query["explain"]}.should eq({"x y", "2", "true"})
  end
end
