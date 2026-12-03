require "../../spec_helper"

module Elasticsearch
  module Test
    class SQLAsyncTest
      include Spec

      context "SQL: Async submit/get/status/delete: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.before_each do
          subject.indices.delete({:index => "sql_test"}) rescue nil
          subject.indices.create({:index => "sql_test"})
          subject.index({:index => "sql_test", :id => "1", :body => {"name" => "a", "n" => 1}})
          subject.index({:index => "sql_test", :id => "2", :body => {"name" => "b", "n" => 2}})
          subject.index({:index => "sql_test", :id => "3", :body => {"name" => "c", "n" => 3}})
          subject.indices.refresh({:index => "sql_test"})
        end

        Spec.after_each do
          subject.indices.delete({:index => "sql_test"}) rescue nil
        end

        it "submits, gets, checks status of and deletes an async search" do
          submitted = subject.sql.query({:body => {"query" => "SELECT name FROM sql_test",
                                                   "wait_for_completion_timeout" => "0ms",
                                                   "keep_on_completion" => true}}).as(JSON::Any)
          id = submitted["id"].as_s

          status = subject.sql.get_async_status({:id => id}).as(JSON::Any)
          status["id"].as_s.should eq id

          # wait until the search completes
          10.times do
            break unless subject.sql.get_async_status({:id => id}).as(JSON::Any)["is_running"].as_bool
            sleep 0.2
          end

          result = subject.sql.get_async({:id => id}).as(JSON::Any)
          result["rows"].as_a.size.should eq 3

          deleted = subject.sql.delete_async({:id => id}).as(JSON::Any)
          deleted["acknowledged"].as_bool.should be_true
        end

        it "requires an id" do
          expect_raises(ArgumentError) { subject.sql.get_async }
          expect_raises(ArgumentError) { subject.sql.get_async_status }
          expect_raises(ArgumentError) { subject.sql.delete_async }
        end
      end
    end
  end
end
