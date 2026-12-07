require "../spec_helper"

alias ESResponse = Elasticsearch::API::Common::Response

describe "Response metadata" do
  it "exposes status, headers and body" do
    headers = HTTP::Headers{"X-Foo" => "bar"}
    r = ESResponse.new(200, JSON.parse(%({"hits":{"total":1}})), headers)
    r.status.should eq 200
    r.headers["X-Foo"].should eq "bar"
    r.body.should be_a(JSON::Any)
    r.warnings.should be_empty
  end

  it "delegates [] and []? to the JSON body" do
    r = ESResponse.new(200, JSON.parse(%({"hits":{"total":1}})), HTTP::Headers.new)
    r["hits"]["total"].as_i.should eq 1
    r["missing"]?.should be_nil
  end

  it "raises on [] for a non-JSON body" do
    r = ESResponse.new(200, "plain", HTTP::Headers.new)
    expect_raises(Exception) { r["x"] }
  end

  it "parses Warning headers, one entry per header" do
    headers = HTTP::Headers.new
    headers.add "Warning", %(299 Elasticsearch-7.10.0-abc "[types removal] Specifying types is deprecated." "Mon, 01 Jan 2024 00:00:00 GMT")
    headers.add "Warning", %(299 Elasticsearch-7.10.0-abc "Quoted \\"thing\\" is deprecated")
    r = ESResponse.new(200, "", headers)
    r.warnings.should eq [
      "[types removal] Specifying types is deprecated.",
      %(Quoted "thing" is deprecated),
    ]
  end

  it "keeps unparseable Warning values verbatim" do
    headers = HTTP::Headers{"Warning" => "weird"}
    ESResponse.new(200, "", headers).warnings.should eq ["weird"]
  end

  it "returns the body by default and the response with :meta => true" do
    c = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9200})
    r = ESResponse.new(200, "ok", HTTP::Headers.new)
    c.unwrap_response(r, {:index => "x"}).should eq "ok"
    c.unwrap_response(r, {:index => "x", :meta => true}).should eq(r)
  end

  # Compile-time check that actions accept :meta (never executed).
  it "compiles actions called with and without :meta" do
    if false
      c = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9200})
      c.search({:index => "i"})
      c.search({:index => "i", :meta => true})
      c.count({:index => "i", :meta => true})
      c.get({:index => "i", :id => "1", :meta => true})
      c.indices.get_settings({:index => "i", :meta => true})
    end
  end
end
