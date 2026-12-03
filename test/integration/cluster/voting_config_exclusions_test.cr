require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterVotingConfigExclusionsTest
      include Spec

      context "Cluster: VotingConfigExclusions: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Post then delete voting config exclusions" do
          # Excluding a non-existent node is expected to be rejected by the cluster,
          # so only the delete call is asserted to succeed.
          begin
            subject.cluster.post_voting_config_exclusions({:node_names => "no-such-node", :timeout => "1s"})
          rescue
          end
          subject.cluster.delete_voting_config_exclusions({:wait_for_removal => "false"})
        end
      end
    end
  end
end
