require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesDataStreamTest
      include Spec

      context "Indices: Data Streams: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        # NOTE: the composable index template API is not part of this client yet,
        # so the template is created with a raw request.
        Spec.before_each do
          subject.indices.perform_request("PUT", "_index_template/test-ds-template",
            {} of String => String,
            {"index_patterns" => ["test-ds-*"],
             "data_stream"    => {} of String => String,
             "priority"       => 200})
        end

        Spec.after_each do
          subject.indices.delete_data_stream({:name => "test-ds-stream"})
          subject.indices.perform_request("DELETE", "_index_template/test-ds-template")
        end

        it "creates, indexes into, gets stats for and deletes a data stream" do
          subject.indices.create_data_stream({:name => "test-ds-stream"})
          subject.indices.get_data_stream({:name => "test-ds-stream"}).as(String).should match /test-ds-stream/

          # data streams only accept op_type=create, which the index action
          # does not send as a query parameter for PUT/POST, so use a raw request
          subject.indices.perform_request("POST", "test-ds-stream/_doc?op_type=create",
            {} of String => String,
            {"@timestamp" => "2024-01-01T00:00:00Z", "message" => "hello"})
          subject.indices.refresh({:index => "test-ds-stream"})

          subject.indices.data_streams_stats({:name => "test-ds-stream"}).as(String).should match /"data_stream_count":1/
          subject.indices.get_data_stream.as(String).should match /test-ds-stream/

          subject.indices.delete_data_stream({:name => "test-ds-stream"})
          subject.indices.get_data_stream({:name => "test-ds-stream"}).as(String).should_not match /"name":"test-ds-stream"/
        end
      end
    end
  end
end
