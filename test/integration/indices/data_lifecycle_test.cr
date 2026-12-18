require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesDataLifecycleTest
      include Spec

      context "Indices: Data Lifecycle: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
        template = "lifecycle-test-template"
        stream = "lifecycle-test-stream"

        # Setup/teardown is local to each example (not Spec.before_each/after_each, which are
        # global and would create a data stream for every other integration spec).
        # No data stream helper exists, so use raw perform_request.
        with_stream = ->(block : Proc(Nil)) do
          subject.perform_request("PUT", "_index_template/#{template}", {} of String => String,
            {"index_patterns" => ["lifecycle-test-*"], "data_stream" => {} of String => String, "priority" => 500})
          subject.perform_request("PUT", "_data_stream/#{stream}", {} of String => String, nil)
          begin
            block.call
          ensure
            subject.perform_request("DELETE", "_data_stream/#{stream}", {} of String => String, nil)
            subject.perform_request("DELETE", "_index_template/#{template}", {} of String => String, nil)
          end
        end

        it "puts, gets and deletes a lifecycle" do
          with_stream.call(-> {
            put = subject.indices.put_data_lifecycle({:name => stream, :body => {"data_retention" => "7d"}})
            put.to_s.should match /acknowledged/
            result = subject.indices.get_data_lifecycle({:name => stream})
            result.to_s.should match /7d/
            subject.indices.delete_data_lifecycle({:name => stream}).to_s.should match /acknowledged/
          })
        end

        it "explains the lifecycle of a backing index" do
          with_stream.call(-> {
            subject.indices.put_data_lifecycle({:name => stream, :body => {"data_retention" => "7d"}})
            backing = subject.perform_request("GET", "_data_stream/#{stream}", {} of String => String, nil).body.as(JSON::Any)
            index = backing["data_streams"][0]["indices"][0]["index_name"].as_s
            result = subject.indices.explain_data_lifecycle({:index => index}).to_s
            result.should match /#{index}/
            result.should match /managed_by_lifecycle/
          })
        end

        it "gets lifecycle stats" do
          subject.indices.get_data_lifecycle_stats.to_s.should match /data_stream_count/
        end
      end
    end
  end
end
