require "../../spec_helper"

module Elasticsearch
  module Test
    class EqlSearchTest
      include Spec

      context "EQL: Search: " do
        subject = Elasticsearch::Test.client

        # Local setup (a global before_each would run once per file compiled into the same spec run).
        setup = -> {
          subject.indices.create({:index => "eql_test_index", :body => {"mappings" => {"properties" => {"@timestamp" => {"type" => "date"}, "event" => {"properties" => {"category" => {"type" => "keyword"}}}}}}})
          subject.index({:index => "eql_test_index", :type => "_doc", :id => "1",
                         :body => {"@timestamp" => "2024-01-01T00:00:00Z", "event" => {"category" => "process"}, "message" => "start"}})
          subject.indices.refresh({:index => "eql_test_index"})
        }

        it "should run a synchronous EQL search" do
          setup.call
          resp = (subject.eql.search({:index => "eql_test_index",
                                      :body  => {"query" => "process where true"}}).as(JSON::Any))
          resp["hits"]["events"].as_a.size.should eq 1
        end

        it "should run an asynchronous EQL search using query params" do
          setup.call
          resp = (subject.eql.search({:index => "eql_test_index", :wait_for_completion_timeout => "0s", :keep_on_completion => "true",
                                      :body => {"query" => "process where true"}}).as(JSON::Any))
          resp["id"].as_s.should_not be_empty
          resp.as_h.has_key?("is_running").should be_true
          resp.as_h.has_key?("is_partial").should be_true
          subject.eql.delete({:id => resp["id"].as_s})
        end

        it "should require body" do
          setup.call
          expect_raises(ArgumentError) do
            subject.eql.search({:index => "eql_test_index"})
          end
        end

        it "should require index" do
          setup.call
          expect_raises(ArgumentError) do
            subject.eql.search
          end
        end

        it "should reject unsupported params" do
          setup.call
          expect_raises(ArgumentError) do
            subject.eql.search({:index => "eql_test_index", :bogus => "x", :body => {"query" => "process where true"}})
          end
        end
      end
    end
  end
end
