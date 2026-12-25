require "../support/fake_transport"

describe "Query rules" do
  it "sends the expected request for every endpoint" do
    client = Elasticsearch::Test::FakeClient.new
    rules = client.query_rules
    body = {"rules" => [] of String}

    rules.put_ruleset({:ruleset_id => "a/b", :body => body})
    rules.get_ruleset({:ruleset_id => "a b"})
    rules.delete_ruleset({:ruleset_id => "rs"})
    rules.list_rulesets
    rules.put_rule({:ruleset_id => "rs", :rule_id => "r?1", :body => body})
    rules.get_rule({:ruleset_id => "rs", :rule_id => "r1"})
    rules.delete_rule({:ruleset_id => "rs", :rule_id => "r1"})
    rules.test({:ruleset_id => "rs", :body => body})

    requests = client.recorder.requests
    requests.map { |r| "#{r.method} #{r.path}" }.should eq [
      "PUT _query_rules/a%2Fb",
      "GET _query_rules/a%20b",
      "DELETE _query_rules/rs",
      "GET _query_rules",
      "PUT _query_rules/rs/_rule/r%3F1",
      "GET _query_rules/rs/_rule/r1",
      "DELETE _query_rules/rs/_rule/r1",
      "POST _query_rules/rs/_test",
    ]
    requests.all?(&.params.empty?).should be_true
    json = body.to_json
    requests.map(&.body).should eq [json, nil, nil, nil, json, nil, nil, json]
  end

  it "sends from and size when listing, without changing the arguments of other calls" do
    client = Elasticsearch::Test::FakeClient.new
    client.query_rules.list_rulesets({:from => 5, :size => 10})
    client.recorder.last.params.should eq({"from" => "5", "size" => "10"})

    arguments = {:ruleset_id => "rs", :rule_id => "r1"}
    client.query_rules.get_rule(arguments)
    arguments.should eq({:ruleset_id => "rs", :rule_id => "r1"})
  end

  it "raises without a request for a missing or invalid argument" do
    client = Elasticsearch::Test::FakeClient.new
    rules = client.query_rules

    expect_raises(ArgumentError, "ruleset_id") { rules.delete_ruleset }
    expect_raises(ArgumentError, "ruleset_id") { rules.get_ruleset({:ruleset_id => " "}) }
    expect_raises(ArgumentError, "rule_id") { rules.delete_rule({:ruleset_id => "rs"}) }
    expect_raises(ArgumentError, "'..'") { rules.delete_rule({:ruleset_id => "rs", :rule_id => ".."}) }
    expect_raises(ArgumentError, "body") { rules.put_ruleset({:ruleset_id => "rs"}) }
    expect_raises(ArgumentError, "body") { rules.test({:ruleset_id => "rs"}) }
    expect_raises(ArgumentError, "bogus") { rules.list_rulesets({:bogus => 1}) }
    client.recorder.requests.should be_empty
  end
end
