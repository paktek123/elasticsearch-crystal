require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotDeleteTest
      include Spec

      context "Snapshot: Delete : " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.snapshot.delete({:repository => "test_cat_repo_1", :snapshot => "snap1", :ignore => 404})
          subject.snapshot.delete_repository({:repository => "test_cat_repo_1", :ignore => 404})
        end

        it "Delete Repository" do
          subject.snapshot.create_repository({:repository => "test_cat_repo_1", :body => {"type" => "fs",
                                                                                          "settings" => {"location" => "test_cat_repo_1_loc"}}})
          subject.snapshot.delete({:repository => "test_cat_repo_1", :snapshot => "snap1", :ignore => 404})
          subject.snapshot.create({:repository => "test_cat_repo_1", :snapshot => "snap1", :wait_for_completion => true})
          subject.snapshot.delete({:repository => "test_cat_repo_1", :snapshot => "snap1"})
        end
      end
    end
  end
end
