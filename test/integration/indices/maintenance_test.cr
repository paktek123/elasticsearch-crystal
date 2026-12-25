require "../../spec_helper"

module Elasticsearch
  module Test
    class IndicesMaintenanceTest
      include Spec

      context "Indices: Maintenance: " do
        subject = Elasticsearch::Test.client

        before_each do
          subject.indices.create({:index => "test", :body => {"settings" => {"number_of_replicas" => 0}}})
          subject.index({:index => "test", :type => "_doc", :id => "1", :body => {"title" => "hello"}, :refresh => true})
        end

        after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
        end

        it "analyzes disk usage" do
          response = subject.indices.disk_usage({:index => "test", :run_expensive_tasks => true})
          response.to_s.should contain("store_size")
        end

        it "returns field usage stats" do
          response = subject.indices.field_usage_stats({:index => "test", :fields => "title"})
          response.as(JSON::Any)["test"]["shards"].as_a.should_not be_empty
        end

        it "reloads search analyzers" do
          response = subject.indices.reload_search_analyzers({:index => "test"})
          response.to_s.should contain("_shards")
        end
      end
    end
  end
end
