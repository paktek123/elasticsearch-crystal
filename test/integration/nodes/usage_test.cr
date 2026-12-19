require "../../spec_helper"

module Elasticsearch
  module Test
    class NodesUsageTest
      include Spec

      context "Nodes: Usage: " do
        subject = Elasticsearch::Test.client

        it "Get nodes usage" do
          subject.nodes.usage
          subject.nodes.usage({:metric => "rest_actions"})
        end
      end
    end
  end
end
