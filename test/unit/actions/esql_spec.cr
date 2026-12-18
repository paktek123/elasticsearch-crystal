require "../support/fake_transport"

describe "ES|QL (fake transport)" do
  client = Elasticsearch::Test::FakeClient.new

  before_each do
    client.recorder.requests.clear
    client.recorder.respond_with
  end

  describe "esql.query" do
    it "POSTs the body to _query with no params" do
      client.esql.query({:body => {"query" => "FROM i"}})
      r = client.recorder.last
      r.method.should eq "POST"
      r.path.should eq "_query"
      r.params.should be_empty
      r.body.should eq %({"query":"FROM i"})
    end

    it "sends format, delimiter, drop_null_columns and allow_partial_results as URL params" do
      client.esql.query({:format => "csv", :delimiter => ";", :drop_null_columns => false, :allow_partial_results => true, :body => {"query" => "FROM i"}})
      client.recorder.last.params["format"].should eq "csv"
      client.recorder.last.params["delimiter"].should eq ";"
      client.recorder.last.params.has_key?("drop_null_columns").should be_true
      client.recorder.last.params.has_key?("allow_partial_results").should be_true
    end

    it "requires a body" do
      expect_raises(ArgumentError, /body/) { client.esql.query }
    end

    it "rejects unknown params" do
      expect_raises(ArgumentError) { client.esql.query({:bogus => "x", :body => {"query" => "FROM i"}}) }
    end
  end

  describe "esql.to_hashes" do
    it "turns columns and values into hashes" do
      response = JSON.parse(%({"columns":[{"name":"a","type":"long"},{"name":"b","type":"keyword"}],"values":[[1,"x"],[2,"y"]]}))
      rows = client.esql.to_hashes(response)
      rows.size.should eq 2
      rows[0]["a"].as_i.should eq 1
      rows[1]["b"].as_s.should eq "y"
    end

    it "raises ArgumentError on an error body" do
      response = JSON.parse(%({"error":{"type":"parsing_exception"},"status":400}))
      expect_raises(ArgumentError, /Not an ES\|QL result/) { client.esql.to_hashes(response) }
    end
  end
end
