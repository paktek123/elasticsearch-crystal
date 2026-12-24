require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotCleanupRepositoryTest
      include Spec

      context "Snapshot: Cleanup Repository: " do
        subject = Elasticsearch::Test.client

        after_each do
          subject.snapshot.delete_repository({:repository => "test_cleanup_repo", :ignore => 404})
        end

        it "Cleanup Repository" do
          subject.snapshot.create_repository({:repository => "test_cleanup_repo", :body => {"type" => "fs", "settings" => {"location" => "test_cleanup_repo_loc"}}})
          response = subject.snapshot.cleanup_repository({:repository => "test_cleanup_repo"}).as(JSON::Any)
          response["results"]["deleted_blobs"].as_i.should be >= 0
        end
      end
    end
  end
end
