require "../../spec_helper"

module Elasticsearch
  module Test
    class ILMLifecycleTest
      include Spec

      context "ILM: Lifecycle: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test_ilm_index_1", :ignore => 404})
          subject.ilm.delete_lifecycle({:policy => "test_ilm_policy_1", :ignore => 404})
        end

        it "Put, get, explain, remove and delete a policy" do
          policy = {"policy" => {"phases" => {"hot" => {"actions" => {} of String => String}}}}
          subject.ilm.put_lifecycle({:policy => "test_ilm_policy_1", :body => policy}).as(JSON::Any)["acknowledged"].as_bool.should be_true

          subject.ilm.get_lifecycle({:policy => "test_ilm_policy_1"}).as(JSON::Any).as_h.has_key?("test_ilm_policy_1").should be_true

          subject.indices.create({:index => "test_ilm_index_1",
                                  :body  => {"settings" => {"index.lifecycle.name" => "test_ilm_policy_1"}}})

          explain = subject.ilm.explain_lifecycle({:index => "test_ilm_index_1"}).as(JSON::Any)
          explain["indices"]["test_ilm_index_1"]["managed"].as_bool.should be_true
          explain["indices"]["test_ilm_index_1"]["policy"].as_s.should eq "test_ilm_policy_1"

          expanded = subject.ilm.explain_lifecycle({:index => "test_ilm_index_*", :expand_wildcards => "open"}).as(JSON::Any)
          expanded["indices"].as_h.has_key?("test_ilm_index_1").should be_true

          subject.ilm.remove_policy({:index => "test_ilm_index_1"}).as(JSON::Any)["has_failures"].as_bool.should be_false

          subject.ilm.delete_lifecycle({:policy => "test_ilm_policy_1"}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        end
      end
    end
  end
end
