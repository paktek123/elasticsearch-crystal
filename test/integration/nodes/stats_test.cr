require "../../spec_helper"

module Elasticsearch
  module Test
    class NodesStatsTest
      include Spec

      context "Nodes: Stats: " do
        subject = Elasticsearch::Test.client

        it "Get stats info" do
          subject.nodes.stats({:metric => "jvm"})
        end
      end
    end
  end
end
