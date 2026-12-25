require "../../spec_helper"

module Elasticsearch
  module Test
    class IngestProcessorGrokTest
      include Spec

      context "Ingest: Processor Grok: " do
        subject = Elasticsearch::Test.client

        it "returns the built-in grok patterns" do
          response = subject.ingest.processor_grok.as(JSON::Any)
          response["patterns"].as_h.has_key?("IP").should be_true
        end
      end
    end
  end
end
