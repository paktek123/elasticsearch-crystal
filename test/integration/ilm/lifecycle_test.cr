require "../../spec_helper"

module Elasticsearch
  module Test
    class ILMLifecycleTest
      include Spec

      context "ILM: Lifecycle: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_ilm_index_1", :ignore => "404"})
          subject.ilm.delete_lifecycle({:policy => "test_ilm_policy_1", :ignore => "404"})
        end

        it "Put, get, explain, remove and delete a policy" do
          policy = {"policy" => {"phases" => {"hot" => {"actions" => {} of String => String}}}}
          subject.ilm.put_lifecycle({:policy => "test_ilm_policy_1", :body => policy})
          subject.ilm.get_lifecycle({:policy => "test_ilm_policy_1"})
          subject.indices.create({:index => "test_ilm_index_1",
                                  :body  => {"settings" => {"index.lifecycle.name" => "test_ilm_policy_1"}}})
          subject.ilm.explain_lifecycle({:index => "test_ilm_index_1"})
          subject.ilm.remove_policy({:index => "test_ilm_index_1"})
          subject.ilm.delete_lifecycle({:policy => "test_ilm_policy_1"})
        end
      end
    end
  end
end
