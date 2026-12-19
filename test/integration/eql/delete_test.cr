require "../../spec_helper"

module Elasticsearch
  module Test
    class EqlDeleteTest
      include Spec

      context "EQL: Delete: " do
        subject = Elasticsearch::Test.client

        # Local setup (a global before_each would run once per file compiled into the same spec run).
        setup = -> {
          subject.indices.create({:index => "eql_test_index", :body => {"mappings" => {"properties" => {"@timestamp" => {"type" => "date"}, "event" => {"properties" => {"category" => {"type" => "keyword"}}}}}}})
          subject.index({:index => "eql_test_index", :type => "_doc", :id => "1",
                         :body => {"@timestamp" => "2024-01-01T00:00:00Z", "event" => {"category" => "process"}, "message" => "start"}})
          subject.indices.refresh({:index => "eql_test_index"})
        }

        it "should call eql.delete on an async search" do
          setup.call
          id = (subject.eql.search({:index => "eql_test_index", :wait_for_completion_timeout => "0s", :keep_on_completion => "true",
                                    :body => {"query" => "process where true"}}).as(JSON::Any))["id"].as_s
          (subject.eql.delete({:id => id}).as(JSON::Any))["acknowledged"].as_bool.should be_true
          # a second delete finds nothing, which raises a typed error
          expect_raises(Elasticsearch::NotFoundError) { subject.eql.delete({:id => id}) }
        end

        it "should require id" do
          setup.call
          expect_raises(ArgumentError) do
            subject.eql.delete
          end
        end
      end
    end
  end
end
