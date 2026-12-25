require "../../spec_helper"

module Elasticsearch
  module Test
    class EsqlViewTest
      include Spec

      context "Esql: Views and queries: " do
        subject = Elasticsearch::Test.client

        # Views are not indices, so the suite's wipe does not remove them.
        Spec.after_each do
          if Elasticsearch::Test.es_version?(">= 9.4")
            subject.esql.delete_view({:name => "esql_test_view", :ignore => 404})
          end
        end

        it "puts, queries, gets and deletes a view" do
          skip_unless_es(">= 9.4")
          subject.index({:index => "esql_view_source", :type => "_doc", :id => "1", :refresh => true, :body => {"n" => 7}})

          put = subject.esql.put_view({:name => "esql_test_view", :body => {"query" => "FROM esql_view_source | KEEP n"}}).as(JSON::Any)
          put["acknowledged"].as_bool.should be_true

          result = subject.esql.query({:body => {"query" => "FROM esql_test_view"}}).as(JSON::Any)
          result["values"].as_a.map { |row| row[0].as_i }.should eq [7]

          views = subject.esql.get_view({:name => "esql_test_view"}).as(JSON::Any)["views"].as_a
          views.map { |view| view["name"].as_s }.should eq ["esql_test_view"]

          deleted = subject.esql.delete_view({:name => "esql_test_view"}).as(JSON::Any)
          deleted["acknowledged"].as_bool.should be_true
        end

        it "lists running queries" do
          skip_unless_es(">= 9.4")
          response = subject.esql.list_queries.as(JSON::Any)
          response["queries"].as_h?.should_not be_nil
        end
      end
    end
  end
end
