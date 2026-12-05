require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesDataLifecycleTest
      include Spec

      context "Indices: Data Lifecycle: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
        template = "lifecycle-test-template"
        stream = "lifecycle-test-stream"

        # No data stream helper exists, so use raw perform_request.
        Spec.before_each do
          subject.perform_request("PUT", "_index_template/#{template}", {} of String => String,
            {"index_patterns" => ["lifecycle-test-*"], "data_stream" => {} of String => String, "priority" => 500})
          subject.perform_request("PUT", "_data_stream/#{stream}", {} of String => String, nil)
        end

        Spec.after_each do
          subject.perform_request("DELETE", "_data_stream/#{stream}", {} of String => String, nil)
          subject.perform_request("DELETE", "_index_template/#{template}", {} of String => String, nil)
        end

        it "puts, gets and deletes a lifecycle" do
          subject.indices.put_data_lifecycle({:name => stream, :body => {"data_retention" => "7d"}})
          result = subject.indices.get_data_lifecycle({:name => stream})
          result.to_s.should match /7d/
          subject.indices.delete_data_lifecycle({:name => stream})
        end

        it "explains the lifecycle of a backing index" do
          subject.indices.put_data_lifecycle({:name => stream, :body => {"data_retention" => "7d"}})
          backing = subject.perform_request("GET", "_data_stream/#{stream}", {} of String => String, nil).body.as(JSON::Any)
          index = backing["data_streams"][0]["indices"][0]["index_name"].as_s
          subject.indices.explain_data_lifecycle({:index => index}).to_s.should match /#{index}/
        end

        it "gets lifecycle stats" do
          subject.indices.get_data_lifecycle_stats.to_s.should match /data_stream_count/
        end

        it "requires name or index" do
          expect_raises(ArgumentError) { subject.indices.put_data_lifecycle }
          expect_raises(ArgumentError) { subject.indices.get_data_lifecycle }
          expect_raises(ArgumentError) { subject.indices.delete_data_lifecycle }
          expect_raises(ArgumentError) { subject.indices.explain_data_lifecycle }
        end
      end
    end
  end
end
