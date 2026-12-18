require "../../spec_helper"

module Elasticsearch
  module Test
    class SQLCursorTest
      include Spec

      context "SQL: Cursor paging and clear_cursor: " do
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

        it "pages with a cursor and clears it" do
          first = subject.sql.query({:body => {"query" => "SELECT name FROM sql_test ORDER BY n", "fetch_size" => 1}}).as(JSON::Any)
          first["rows"].as_a.size.should eq 1
          cursor = first["cursor"].as_s

          second = subject.sql.query({:body => {"cursor" => cursor}}).as(JSON::Any)
          second["rows"].as_a.size.should eq 1
          next_cursor = second["cursor"].as_s

          result = subject.sql.clear_cursor({:body => {"cursor" => next_cursor}}).as(JSON::Any)
          result["succeeded"].as_bool.should be_true
        end
      end
    end
  end
end
