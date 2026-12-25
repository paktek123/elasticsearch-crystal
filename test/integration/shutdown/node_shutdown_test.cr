require "../../spec_helper"

module Elasticsearch
  module Test
    class NodeShutdownTest
      include Spec

      context "Shutdown: Node shutdown: " do
        subject = Elasticsearch::Test.client
        # The shutdown APIs take a node ID; `_local` is not resolved by them.
        local_node_id = -> { subject.nodes.info({:node_id => "_local"}).as(JSON::Any)["nodes"].as_h.keys.first }

        # A leftover record would affect shard allocation in later specs.
        Spec.after_each do
          subject.shutdown.delete_node({:node_id => local_node_id.call, :ignore => 404})
        end

        it "puts, gets and deletes a restart record for the local node" do
          node_id = local_node_id.call

          put = subject.shutdown.put_node({:node_id => node_id, :body => {"type" => "restart", "reason" => "client spec"}}).as(JSON::Any)
          put["acknowledged"].as_bool.should be_true

          nodes = subject.shutdown.get_node({:node_id => node_id}).as(JSON::Any)["nodes"].as_a
          nodes.size.should eq(1)
          nodes[0]["node_id"].as_s.should eq(node_id)
          nodes[0]["type"].as_s.downcase.should eq("restart")

          deleted = subject.shutdown.delete_node({:node_id => node_id}).as(JSON::Any)
          deleted["acknowledged"].as_bool.should be_true

          subject.shutdown.get_node.as(JSON::Any)["nodes"].as_a.should be_empty
        end
      end
    end
  end
end
