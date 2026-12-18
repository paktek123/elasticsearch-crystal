require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsReindexTasksTest
      include Spec

      context "Actions: Reindex task APIs (ES >= 9.5): " do
        subject = Elasticsearch::Test.client

        # These endpoints only exist on ES 9.5+; on older servers the example is pending.
        if Elasticsearch::Test.es_version?(">= 9.5")
          it "starts a throttled async reindex, then lists, gets and cancels it" do
            begin
              subject.indices.create({:index => "reindex_src"})
              50.times do |i|
                subject.index({:index => "reindex_src", :type => "_doc", :id => i.to_s, :body => {"a" => "b"}})
              end
              subject.indices.refresh({:index => "reindex_src"})

              # Throttled so the task is still running when it is listed and cancelled.
              response = subject.perform_request(
                "POST", "_reindex",
                {"wait_for_completion" => "false", "requests_per_second" => "1"},
                {"source" => {"index" => "reindex_src"}, "dest" => {"index" => "reindex_dst"}})
              task_id = response.body.as(JSON::Any)["task"].as_s

              list = subject.list_reindex({:detailed => "true"}).as(JSON::Any)
              list.to_json.should contain(task_id.split(':').last)

              status = subject.get_reindex({:task_id => task_id}).as(JSON::Any)
              status["completed"].as_bool.should be_false

              cancelled = subject.cancel_reindex({:task_id => task_id}).as(JSON::Any)
              # With wait_for_completion (the default) the response is the cancelled task's
              # own result, which reports the cancellation as its failure.
              error = cancelled["error"]?
              (error.nil? || error.to_json.includes?("task_cancelled_exception")).should be_true
            ensure
              subject.indices.delete({:index => "reindex_src"})
              subject.indices.delete({:index => "reindex_dst"})
            end
          end
        else
          pending "starts, lists, gets and cancels a reindex (needs Elasticsearch 9.5+)" { }
        end
      end
    end
  end
end
