require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesDataStreamTest
      include Spec

      context "Indices: Data Streams: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "creates, indexes into, gets stats for and deletes a data stream" do
          # NOTE: the composable index template API is not part of this client yet,
          # so the template is created with a raw request. Set up and tear down
          # inside the example (not in global hooks) so other indices specs, whose
          # templates may overlap `test-ds-*`, are unaffected.
          subject.indices.perform_request("PUT", "_index_template/test-ds-template",
            {} of String => String,
            {"index_patterns" => ["test-ds-*"],
             "data_stream"    => {} of String => String,
             "priority"       => 200})
          begin
            subject.indices.create_data_stream({:name => "test-ds-stream"})
            ds = subject.indices.get_data_stream({:name => "test-ds-stream"}).as(JSON::Any)
            ds["data_streams"][0]["name"].as_s.should eq "test-ds-stream"

            # data streams only accept op_type=create, which the index action
            # does not send as a query parameter for PUT/POST, so use a raw request
            subject.indices.perform_request("POST", "test-ds-stream/_doc?op_type=create",
              {} of String => String,
              {"@timestamp" => "2024-01-01T00:00:00Z", "message" => "hello"})
            subject.indices.refresh({:index => "test-ds-stream"})

            stats = subject.indices.data_streams_stats({:name => "test-ds-stream"}).as(JSON::Any)
            stats["data_stream_count"].as_i.should eq 1
            all = subject.indices.get_data_stream.as(JSON::Any)
            all["data_streams"].as_a.map { |d| d["name"].as_s }.should contain "test-ds-stream"

            subject.indices.delete_data_stream({:name => "test-ds-stream"})
            gone = subject.indices.get_data_stream({:name => "test-ds-stream", :ignore => 404}).as(JSON::Any)
            gone["error"]["type"].as_s.should eq "index_not_found_exception"
          ensure
            subject.indices.delete_data_stream({:name => "test-ds-stream", :ignore => 404})
            subject.indices.perform_request("DELETE", "_index_template/test-ds-template", {:ignore => 404})
          end
        end
      end
    end
  end
end
