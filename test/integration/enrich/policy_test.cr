require "../../spec_helper"

module Elasticsearch
  module Test
    class EnrichPolicyTest
      include Spec

      context "Enrich: Policy: " do
        subject = Elasticsearch::Test.client

        # The pipeline goes first: a policy that a pipeline uses cannot be deleted.
        Spec.after_each do
          subject.ingest.delete_pipeline({:id => "enrich-test", :ignore => 404})
          subject.enrich.delete_policy({:name => "enrich-test", :ignore => 404})
        end

        it "executes a policy and uses it in a pipeline" do
          subject.index({:index => "enrich-users", :type => "_doc", :id => "1", :body => {"email" => "a@example.com", "first_name" => "Ada"}})
          subject.indices.refresh({:index => "enrich-users"})

          subject.enrich.put_policy({:name => "enrich-test", :body => {"match" => {
            "indices" => "enrich-users", "match_field" => "email", "enrich_fields" => ["first_name"],
          }}})
          subject.enrich.execute_policy({:name => "enrich-test", :wait_for_completion => true})

          policies = subject.enrich.get_policy({:name => "enrich-test"}).as(JSON::Any)
          policies["policies"][0]["config"]["match"]["name"].should eq "enrich-test"
          subject.enrich.stats.as(JSON::Any)["coordinator_stats"].as_a.empty?.should be_false

          subject.ingest.put_pipeline({:id => "enrich-test", :body => {"processors" => [
            {"enrich" => {"policy_name" => "enrich-test", "field" => "email", "target_field" => "user"}},
          ]}})
          result = subject.ingest.simulate({:id => "enrich-test", :body => {"docs" => [{"_source" => {"email" => "a@example.com"}}]}}).as(JSON::Any)
          result["docs"][0]["doc"]["_source"]["user"]["first_name"].should eq "Ada"

          subject.ingest.delete_pipeline({:id => "enrich-test"})
          subject.enrich.delete_policy({:name => "enrich-test"}).as(JSON::Any)["acknowledged"].should eq true
        end
      end
    end
  end
end
