require "../../spec_helper"

module Elasticsearch
  module Test
    class NodesShutdownTest
      include Spec

      context "Nodes: Shutdown: " do
        subject = Elasticsearch::Test.client

        it "Shutdown a node" do
          # not going to do this test, need to first spin up a new node and then shut it down
          #subject.nodes.shutdown({:node_id => "TestNode"})
        end
      end
    end
  end
end
