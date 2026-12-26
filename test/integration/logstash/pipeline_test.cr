require "../../spec_helper"

module Elasticsearch
  module Test
    class LogstashPipelineTest
      include Spec

      context "Logstash: Pipeline: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.logstash.delete_pipeline({:id => "crystal-test", :ignore => 404})
        end

        it "puts, gets and deletes a pipeline" do
          subject.logstash.put_pipeline({:id => "crystal-test", :body => {
            "description"       => "crystal client test",
            "last_modified"     => "2026-01-01T00:00:00.000Z",
            "pipeline"          => "input { stdin {} } output { stdout {} }",
            "pipeline_metadata" => {"type" => "logstash_pipeline", "version" => "1"},
            "pipeline_settings" => {"pipeline.workers" => 1},
            "username"          => "crystal",
          }})

          found = subject.logstash.get_pipeline({:id => "crystal-test"}).as(JSON::Any)
          found["crystal-test"]["description"].should eq "crystal client test"

          subject.logstash.delete_pipeline({:id => "crystal-test"})
          response = subject.logstash.get_pipeline({:id => "crystal-test", :ignore => 404})
          response.to_s.should_not contain "crystal client test"
        end
      end
    end
  end
end
