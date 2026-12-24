require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotCloneTest
      include Spec

      context "Snapshot: Clone: " do
        subject = Elasticsearch::Test.client

        after_each do
          subject.snapshot.delete({:repository => "test_clone_repo", :snapshot => "snap1", :ignore => 404})
          subject.snapshot.delete({:repository => "test_clone_repo", :snapshot => "snap2", :ignore => 404})
          subject.snapshot.delete_repository({:repository => "test_clone_repo", :ignore => 404})
        end

        it "Clone" do
          subject.snapshot.create_repository({:repository => "test_clone_repo", :body => {"type" => "fs", "settings" => {"location" => "test_clone_repo_loc"}}})
          subject.indices.create({:index => "test_clone_index"})
          subject.snapshot.create({:repository => "test_clone_repo", :snapshot => "snap1", :wait_for_completion => true})
          subject.snapshot.clone({:repository => "test_clone_repo", :snapshot => "snap1", :target_snapshot => "snap2",
                                  :body => {"indices" => "test_clone_index"}})
          response = subject.snapshot.get({:repository => "test_clone_repo", :snapshot => "_all", :sort => "name",
                                           :order => "asc", :size => 10, :index_names => true}).as(JSON::Any)
          response["snapshots"].as_a.map(&.["snapshot"].as_s).should eq ["snap1", "snap2"]
        end
      end
    end
  end
end
