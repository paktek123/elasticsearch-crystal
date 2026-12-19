require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesShrinkTest
      include Spec

      context "Indices: Shrink: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
          subject.indices.delete({:index => "test2", :ignore => 404})
        end

        it "shrink an index into another one" do
          subject.indices.create({:index => "test", :body => {"settings" => {"number_of_shards" => 2, "number_of_replicas" => 0}}})
          subject.indices.put_settings({:index => "test", :body => {"settings" => {"index.blocks.write" => true}}})
          subject.indices.shrink({:index => "test", :target => "test2"})
        end
      end
    end
  end
end
