require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesDataStreamOptionsTest
      include Spec

      context "Indices: Data Stream Options: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})
        stream = "test-dsopt-stream"

        create_stream = -> do
          subject.indices.put_index_template({:name => "test-dsopt-template", :body => {
            "index_patterns" => ["test-dsopt-*"],
            "data_stream"    => {} of String => String,
            "priority"       => 200,
          }})
          subject.indices.create_data_stream({:name => stream})
        end

        Spec.after_each do
          subject.indices.delete_data_stream({:name => stream, :ignore => 404})
          subject.indices.perform_request("DELETE", "_index_template/test-dsopt-template", {:ignore => 404})
          subject.indices.delete({:index => "test-block", :ignore => 404})
        end

        it "puts, gets and deletes data stream options" do
          skip_unless_es(">= 8.19")
          create_stream.call

          put = subject.indices.put_data_stream_options({:name => stream, :body => {"failure_store" => {"enabled" => true}}}).as(JSON::Any)
          put["acknowledged"].should eq(true)
          got = subject.indices.get_data_stream_options({:name => stream}).as(JSON::Any)
          got["data_streams"][0]["options"]["failure_store"]["enabled"].should eq(true)

          deleted = subject.indices.delete_data_stream_options({:name => stream}).as(JSON::Any)
          deleted["acknowledged"].should eq(true)
        end

        it "puts and gets data stream settings" do
          skip_unless_es(">= 9.1")
          create_stream.call

          subject.indices.put_data_stream_settings({:name => stream, :body => {"index.number_of_shards" => 2}})
          got = subject.indices.get_data_stream_settings({:name => stream}).as(JSON::Any)
          got["data_streams"][0]["name"].as_s.should eq stream
          got["data_streams"][0]["settings"].to_json.should contain "number_of_shards"
        end

        it "puts and gets data stream mappings" do
          skip_unless_es(">= 9.2")
          create_stream.call

          subject.indices.put_data_stream_mappings({:name => stream, :body => {"properties" => {"user_name" => {"type" => "keyword"}}}})
          got = subject.indices.get_data_stream_mappings({:name => stream}).as(JSON::Any)
          got["data_streams"][0]["name"].as_s.should eq stream
          got["data_streams"][0]["mappings"].to_json.should contain "user_name"
        end

        it "removes a write block from an index" do
          skip_unless_es(">= 9.1")
          subject.indices.create({:index => "test-block"})
          subject.indices.add_block({:index => "test-block", :block => "write"})

          resp = subject.indices.remove_block({:index => "test-block", :block => "write"}).as(JSON::Any)
          resp["acknowledged"].should eq(true)
        end
      end
    end
  end
end
