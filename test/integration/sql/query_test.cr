require "../../spec_helper"

module Elasticsearch
  module Test
    class SQLQueryTest
      include Spec

      context "SQL: Query: " do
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

        it "runs a query and returns JSON" do
          result = subject.sql.query({:body => {"query" => "SELECT name FROM sql_test ORDER BY n"}}).as(JSON::Any)
          result["rows"].as_a.size.should eq 3
        end

        it "returns the raw body string for csv" do
          result = subject.sql.query({:format => "csv", :body => {"query" => "SELECT name FROM sql_test ORDER BY n"}})
          result.should be_a(String)
          result.as(String).should contain("name")
        end

        it "returns the raw body string for txt" do
          result = subject.sql.query({:format => "txt", :body => {"query" => "SELECT name FROM sql_test ORDER BY n"}})
          result.should be_a(String)
        end

        it "raises on invalid params" do
          expect_raises(ArgumentError) do
            subject.sql.query({:foo => "bar", :body => {"query" => "SELECT 1"}})
          end
        end

        it "requires a body" do
          expect_raises(ArgumentError) { subject.sql.query }
        end
      end
    end
  end
end
