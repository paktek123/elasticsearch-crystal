require "../../spec_helper"

module Elasticsearch
  module Test
    class EqlGetStatusTest
      include Spec

      context "EQL: GetStatus: " do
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

        it "should call eql.get_status on an async search" do
          id = JSON.parse(subject.eql.search({:index => "eql_test_index", :wait_for_completion_timeout => "0s", :keep_on_completion => "true",
                                              :body => {"query" => "process where true"}}).to_s)["id"].as_s
          resp = JSON.parse(subject.eql.get_status({:id => id}).to_s)
          resp["id"].as_s.should eq id
          resp.as_h.has_key?("is_running").should be_true
          subject.eql.delete({:id => id})
        end

        it "should require id" do
          expect_raises(ArgumentError) do
            subject.eql.get_status
          end
        end
      end
    end
  end
end
