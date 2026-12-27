require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesStatsTest
      include Spec

      context "Indices: Stats: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
        end

        it "stats" do
          subject.indices.create({:index => "test"})
          subject.indices.stats({:index => "test", :level => "shards"})
        end

        it "limits the statistics to a metric" do
          subject.indices.create({:index => "test"})
          result = subject.indices.stats({:index => "test", :metric => "docs"})
          primaries = result.as(JSON::Any)["_all"]["primaries"].as_h
          primaries.has_key?("docs").should be_true
          primaries.has_key?("store").should be_false
        end
      end
    end
  end
end
