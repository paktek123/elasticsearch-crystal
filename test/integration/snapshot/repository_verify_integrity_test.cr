require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotRepositoryVerifyIntegrityTest
      include Spec

      context "Snapshot: Repository Verify Integrity: " do
        subject = Elasticsearch::Test.client

        after_each do
          subject.snapshot.delete({:repository => "test_integrity_repo", :snapshot => "snap1", :ignore => 404})
          subject.snapshot.delete_repository({:repository => "test_integrity_repo", :ignore => 404})
        end

        it "Repository Verify Integrity" do
          skip_unless_es(">= 9.0")
          subject.snapshot.create_repository({:repository => "test_integrity_repo", :body => {"type" => "fs", "settings" => {"location" => "test_integrity_repo_loc"}}})
          subject.snapshot.create({:repository => "test_integrity_repo", :snapshot => "snap1", :wait_for_completion => true})
          response = subject.snapshot.repository_verify_integrity({:repository => "test_integrity_repo"}).as(JSON::Any)
          response["results"]["result"].as_s.should eq "pass"
        end
      end
    end
  end
end
