require "../../spec_helper"

module Elasticsearch
  module Test
    class SnapshotRepositoryAnalyzeTest
      include Spec

      context "Snapshot: Repository Analyze: " do
        subject = Elasticsearch::Test.client

        after_each do
          subject.snapshot.delete_repository({:repository => "test_analyze_repo", :ignore => 404})
        end

        it "Repository Analyze" do
          subject.snapshot.create_repository({:repository => "test_analyze_repo", :body => {"type" => "fs", "settings" => {"location" => "test_analyze_repo_loc"}}})
          response = subject.snapshot.repository_analyze({:repository => "test_analyze_repo", :blob_count => 10,
                                                          :max_blob_size => "1mb", :max_total_data_size => "10mb",
                                                          :timeout => "120s"}).as(JSON::Any)
          response["blob_count"].as_i.should eq 10
        end
      end
    end
  end
end
