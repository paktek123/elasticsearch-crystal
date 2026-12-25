require "../../spec_helper"

module Elasticsearch
  module Test
    class SLMLifecycleTest
      include Spec

      context "SLM: Lifecycle: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.slm.delete_lifecycle({:policy_id => "test_slm_policy_1", :ignore => 404})
          subject.snapshot.delete({:repository => "test_slm_repo", :snapshot => "test_slm_snap*", :ignore => 404})
          subject.snapshot.delete_repository({:repository => "test_slm_repo", :ignore => 404})
          subject.indices.delete({:index => "test_slm_index", :ignore => 404})
        end

        it "Put, get, execute and delete a policy" do
          subject.snapshot.create_repository({:repository => "test_slm_repo", :body => {"type" => "fs", "settings" => {"location" => "/tmp/test_slm_repo_loc"}}})
          subject.indices.create({:index => "test_slm_index"})

          policy = {"schedule"   => "0 30 1 * * ?",
                    "name"       => "test_slm_snap",
                    "repository" => "test_slm_repo",
                    "config"     => {"indices" => "test_slm_index", "include_global_state" => false}}
          subject.slm.put_lifecycle({:policy_id => "test_slm_policy_1", :body => policy}).as(JSON::Any)["acknowledged"].as_bool.should be_true

          subject.slm.get_lifecycle({:policy_id => "test_slm_policy_1"}).as(JSON::Any).as_h.has_key?("test_slm_policy_1").should be_true

          snapshot_name = subject.slm.execute_lifecycle({:policy_id => "test_slm_policy_1"}).as(JSON::Any)["snapshot_name"].as_s
          snapshot_name.should start_with "test_slm_snap"

          # Execution is asynchronous: wait so that cleanup does not race the running snapshot.
          state = ""
          60.times do
            response = subject.snapshot.get({:repository => "test_slm_repo", :snapshot => snapshot_name, :ignore => 404}).as(JSON::Any)
            state = response["snapshots"]?.try(&.as_a.first?).try(&.["state"].as_s) || ""
            break unless state.empty? || state == "IN_PROGRESS"
            sleep 500.milliseconds
          end
          state.should eq "SUCCESS"

          subject.slm.delete_lifecycle({:policy_id => "test_slm_policy_1"}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        end
      end
    end
  end
end
