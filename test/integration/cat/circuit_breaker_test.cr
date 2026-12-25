require "../../spec_helper"

describe "Cat: circuit_breaker" do
  client = Elasticsearch::Test.client

  it "returns a table" do
    skip_unless_es(">= 9.3")
    client.cat.circuit_breaker({:v => true}).as(String)
  end

  it "returns JSON filtered by pattern" do
    skip_unless_es(">= 9.3")
    rows = client.cat.circuit_breaker({:circuit_breaker_patterns => "parent", :format => "json"}).as(JSON::Any).as_a
    rows.should_not be_empty
    rows.each { |row| row["breaker"].as_s.should eq "parent" }
  end
end
