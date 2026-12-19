require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesAddBlockTest
      include Spec

      context "Indices: AddBlock: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
          subject.indices.delete({:index => "test2", :ignore => 404})
        end

        it "add a write block to an index" do
          subject.indices.create({:index => "test"})
          resp = subject.indices.add_block({:index => "test", :block => "write"})
          resp.as(JSON::Any)["acknowledged"].should eq(true)
        end

        it "raises when block is missing" do
          expect_raises(ArgumentError) { subject.indices.add_block({:index => "test"}) }
        end
      end
    end
  end
end
