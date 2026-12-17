require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionReindexTest
      include Spec

      context "Action: Reindex: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.before_each do
          subject.indices.create({:index => "reindex_src"})
          subject.index({:index => "reindex_src", :id => "1", :refresh => "true", :body => {"title" => "Test 1"}})
        end

        Spec.after_each do
          subject.indices.delete({:index => "reindex_src"})
          subject.indices.delete({:index => "reindex_dst"})
        end

        it "should reindex synchronously" do
          subject.reindex({:refresh => "true", :body => {"source" => {"index" => "reindex_src"}, "dest" => {"index" => "reindex_dst"}}})
          subject.count({:index => "reindex_dst"}).as(JSON::Any)["count"].as_i.should eq(1)
        end

        it "should return a task id with wait_for_completion=false that tasks.get can read" do
          response = subject.reindex({:wait_for_completion => "false", :body => {"source" => {"index" => "reindex_src"}, "dest" => {"index" => "reindex_dst"}}}).as(JSON::Any)
          task_id = response["task"].as_s
          task = subject.tasks.get({:task_id => task_id, :wait_for_completion => "true"}).as(JSON::Any)
          task["completed"].as_bool.should be_true
        end

        it "should raise ArgumentError without body" do
          expect_raises(ArgumentError) { subject.reindex }
        end

        it "should raise ArgumentError for rethrottle without required args" do
          expect_raises(ArgumentError) { subject.reindex_rethrottle({:task_id => "a:1"}) }
          expect_raises(ArgumentError) { subject.update_by_query_rethrottle({:requests_per_second => "1"}) }
          expect_raises(ArgumentError) { subject.delete_by_query_rethrottle({:task_id => "a:1"}) }
        end
      end
    end
  end
end
