require "../../spec_helper"

module Elasticsearch
  module Test
    class SimulateIngestTest
      include Spec

      context "Simulate: Ingest: " do
        subject = Elasticsearch::Test.client

        it "runs an inline pipeline substitution" do
          response = subject.simulate.ingest({:pipeline => "substitute", :body => {
            "docs"                   => [{"_index" => "test", "_source" => {"a" => "b"}}],
            "pipeline_substitutions" => {
              "substitute" => {"processors" => [{"set" => {"field" => "foo", "value" => "bar"}}]},
            },
          }}).as(JSON::Any)
          response["docs"][0]["doc"]["_source"]["foo"].as_s.should eq("bar")
        end
      end
    end
  end
end
