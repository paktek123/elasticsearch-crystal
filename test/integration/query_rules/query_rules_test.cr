require "../../spec_helper"

describe "Query rules" do
  client = Elasticsearch::Test.client
  ruleset = "es-crystal-ruleset"
  index = "es-crystal-query-rules-index"

  after_each do
    # 403: the license does not include query rules
    client.query_rules.delete_ruleset({:ruleset_id => ruleset, :ignore => [403, 404]})
  end

  it "manages a ruleset and its rules and pins a document in a search" do
    skip_unless_es(">= 8.16")
    client.index({:index => index, :type => "_doc", :id => "1", :body => {"title" => "ruby"}})
    client.index({:index => index, :type => "_doc", :id => "2", :refresh => true, :body => {"title" => "crystal"}})
    rule = {
      "type"     => "pinned",
      "criteria" => [{"type" => "exact", "metadata" => "user_query", "values" => ["crystal"]}],
      "actions"  => {"ids" => ["1"]},
    }

    begin
      client.query_rules.put_ruleset({:ruleset_id => ruleset, :body => {"rules" => [rule.merge({"rule_id" => "pin"})]}})
    rescue ex : Elasticsearch::AuthorizationError
      raise ex unless ex.message.try(&.includes?("license"))
      pending!("query rules need an Enterprise or trial license")
    end

    response = client.query_rules.get_ruleset({:ruleset_id => ruleset}).as(JSON::Any)
    response["rules"][0]["rule_id"].as_s.should eq "pin"

    client.query_rules.put_rule({:ruleset_id => ruleset, :rule_id => "extra", :body => rule})
    response = client.query_rules.get_rule({:ruleset_id => ruleset, :rule_id => "extra"}).as(JSON::Any)
    response["type"].as_s.should eq "pinned"
    client.query_rules.delete_rule({:ruleset_id => ruleset, :rule_id => "extra"})

    response = client.query_rules.list_rulesets({:from => 0, :size => 100}).as(JSON::Any)
    response["results"].as_a.map(&.["ruleset_id"].as_s).should contain ruleset

    criteria = {"user_query" => "crystal"}
    response = client.query_rules.test({:ruleset_id => ruleset, :body => {"match_criteria" => criteria}}).as(JSON::Any)
    response["total_matched_rules"].as_i.should eq 1

    response = client.search({:index => index, :body => {"retriever" => {"rule" => {
      "ruleset_ids"    => [ruleset],
      "match_criteria" => criteria,
      "retriever"      => {"standard" => {"query" => {"match" => {"title" => "crystal"}}}},
    }}}}).as(JSON::Any)
    response["hits"]["hits"][0]["_id"].as_s.should eq "1"

    response = client.query_rules.delete_ruleset({:ruleset_id => ruleset}).as(JSON::Any)
    response["acknowledged"].as_bool.should be_true
  end
end
