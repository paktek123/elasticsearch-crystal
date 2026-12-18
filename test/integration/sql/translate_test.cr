require "../../spec_helper"

module Elasticsearch
  module Test
    class SQLTranslateTest
      include Spec

      context "SQL: Translate: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        Spec.before_each do
          subject.indices.delete({:index => "sql_test"}) rescue nil
          subject.indices.create({:index => "sql_test"})
          subject.index({:index => "sql_test", :type => "_doc", :id => "1", :body => {"name" => "a", "n" => 1}})
          subject.index({:index => "sql_test", :type => "_doc", :id => "2", :body => {"name" => "b", "n" => 2}})
          subject.index({:index => "sql_test", :type => "_doc", :id => "3", :body => {"name" => "c", "n" => 3}})
          subject.indices.refresh({:index => "sql_test"})
        end

        Spec.after_each do
          subject.indices.delete({:index => "sql_test"}) rescue nil
        end

        it "translates SQL into Query DSL" do
          result = subject.sql.translate({:body => {"query" => "SELECT name FROM sql_test WHERE n > 1"}}).as(JSON::Any)
          result.as_h.has_key?("query").should be_true
        end
      end
    end
  end
end
