require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesFlushTest
      include Spec
      context "Indices: Flush Test: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test_index", :ignore => 404})
        end

        it "flushes an existing index" do
          subject.indices.create({:index => "test_index", :body => {"settings" => {"number_of_replicas" => "0"}}})
          subject.cluster.health({:wait_for_status => "green"})
          response = subject.indices.flush({:index => "test_index"}).as(JSON::Any)
          response["_shards"]["failed"].as_i.should eq 0
        end
      end
    end
  end
end
