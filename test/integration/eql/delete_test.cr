require "../../spec_helper"

module Elasticsearch
  module Test
    class EqlDeleteTest
      include Spec

      context "EQL: Delete: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.before_each do
          subject.indices.create({:index => "eql_test_index", :body => {"mappings" => {"properties" => {"@timestamp" => {"type" => "date"}, "event" => {"properties" => {"category" => {"type" => "keyword"}}}}}}})
          subject.index({:index => "eql_test_index", :type => "_doc", :id => "1",
                         :body => {"@timestamp" => "2024-01-01T00:00:00Z", "event" => {"category" => "process"}, "message" => "start"}})
          subject.indices.refresh({:index => "eql_test_index"})
        end

        Spec.after_each do
          subject.indices.delete({:index => "eql_test_index"})
        end

        it "should call eql.delete on an async search" do
          id = JSON.parse(subject.eql.search({:index => "eql_test_index", :wait_for_completion_timeout => "0s", :keep_on_completion => "true",
                                              :body => {"query" => "process where true"}}).to_s)["id"].as_s
          JSON.parse(subject.eql.delete({:id => id}).to_s)["acknowledged"].as_bool.should be_true
          # a second delete finds nothing
          JSON.parse(subject.eql.delete({:id => id}).to_s)["status"].as_i.should eq 404
        end

        it "should require id" do
          expect_raises(ArgumentError) do
            subject.eql.delete
          end
        end
      end
    end
  end
end
