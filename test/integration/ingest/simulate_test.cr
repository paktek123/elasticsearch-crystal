require "../../spec_helper"

module Elasticsearch
  module Test
    class IngestSimulatePipelineTest
      include Spec

      context "Ingest: Simulate Pipeline: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.ingest.delete_pipeline({:id => "test", :ignore => 404})
        end

        it "Delete a pipeline" do
          subject.ingest.put_pipeline({:id => "test", :body => {"description" => "describe pipeline",
                                                                "processors" => [{"set" => {"field" => "foo", "value" => "bar"}}]}})
          subject.ingest.simulate({:id => "test", :body => {"docs" => [{"_source" => {"a" => "b"}}]}})
        end
      end
    end
  end
end
