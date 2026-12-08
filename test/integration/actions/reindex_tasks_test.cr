require "../../spec_helper"

module Elasticsearch
  module Test
    class ActionsReindexTasksTest
      include Spec

      context "Actions: Reindex task APIs (ES >= 9.5): " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "starts an async reindex, then lists, gets and cancels it" do
          # Gate: these endpoints only exist on ES 9.5+
          version = subject.info.as(JSON::Any)["version"]["number"].as_s
          major, minor = version.split(".").first(2).map(&.to_i)
          next unless major > 9 || (major == 9 && minor >= 5)

          subject.indices.delete({:index => "reindex_src"}) rescue nil
          subject.indices.delete({:index => "reindex_dst"}) rescue nil
          subject.index({:index => "reindex_src", :id => "1", :body => {"a" => "b"}, :refresh => "true"})

          # Note: wait_for_completion on POST /_reindex is passed as a query param
          # by the reindex action (see #21); until it lands, issue it directly.
          response = HTTP::Client.post(
            "http://localhost:9250/_reindex?wait_for_completion=false",
            headers: HTTP::Headers{"Content-Type" => "application/json"},
            body: {"source" => {"index" => "reindex_src"}, "dest" => {"index" => "reindex_dst"}}.to_json)
          task_id = JSON.parse(response.body)["task"].as_s

          subject.list_reindex({:detailed => "true"})
          subject.get_reindex({:task_id => task_id})
          subject.cancel_reindex({:task_id => task_id})
        end
      end
    end
  end
end
