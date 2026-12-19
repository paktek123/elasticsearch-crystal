require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotRestoreTest
      include Spec

      context "Snapshot: Restore : " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.snapshot.delete({:repository => "test_cat_repo_1", :snapshot => "snap1", :ignore => 404})
          subject.snapshot.delete_repository({:repository => "test_cat_repo_1", :ignore => 404})
          subject.indices.delete({:index => "restore_src", :ignore => 404})
        end

        it "Restore snapshot" do
          subject.snapshot.create_repository({:repository => "test_cat_repo_1", :body => {"type" => "fs",
                                                                                          "settings" => {"location" => "test_cat_repo_1_loc"}}})
          subject.snapshot.delete({:repository => "test_cat_repo_1", :snapshot => "snap1", :ignore => 404})
          # Snapshot and restore one index only: restoring the whole cluster state collides
          # with system indices that already exist.
          subject.indices.create({:index => "restore_src", :body => {"settings" => {"number_of_shards" => 1, "number_of_replicas" => 0}}})
          subject.snapshot.create({:repository => "test_cat_repo_1", :snapshot => "snap1", :wait_for_completion => true,
                                   :body => {"indices" => "restore_src", "include_global_state" => false}})
          subject.indices.delete({:index => "restore_src"})
          subject.snapshot.restore({:repository => "test_cat_repo_1", :snapshot => "snap1", :wait_for_completion => true,
                                    :body => {"indices" => "restore_src", "include_global_state" => false}})
          subject.indices.exists({:index => "restore_src"}).should be_true
        end
      end
    end
  end
end
