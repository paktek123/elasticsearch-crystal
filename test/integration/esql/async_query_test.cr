require "../../spec_helper"

module Elasticsearch
  module Test
    class EsqlAsyncQueryTest
      include Spec

      context "Esql: Async query: " do
        subject = Elasticsearch::Test.client

        submit = -> do
          subject.indices.create({:index => "esql_async_test"})
          subject.index({:index => "esql_async_test", :type => "_doc", :id => "1", :body => {"n" => 1}})
          subject.indices.refresh({:index => "esql_async_test"})

          subject.esql.async_query({
            :wait_for_completion_timeout => "0s",
            :keep_on_completion          => true,
            :body                        => {"query" => "FROM esql_async_test | STATS total = SUM(n)"},
          }).as(JSON::Any)["id"].as_s
        end

        it "submits, polls until finished and deletes" do
          skip_unless_es(">= 8.13")
          id = submit.call

          result = subject.esql.async_query_get({:id => id}).as(JSON::Any)
          50.times do
            break unless result["is_running"].as_bool
            sleep 100.milliseconds
            result = subject.esql.async_query_get({:id => id}).as(JSON::Any)
          end
          result["is_running"].as_bool.should be_false
          result["values"][0][0].as_i.should eq 1

          subject.esql.async_query_delete({:id => id}).as(JSON::Any)["acknowledged"].as_bool.should be_true
        end

        it "stops a query" do
          skip_unless_es(">= 8.18")
          id = submit.call

          result = subject.esql.async_query_stop({:id => id}).as(JSON::Any)
          result["is_running"].as_bool.should be_false

          subject.esql.async_query_delete({:id => id})
        end
      end
    end
  end
end
