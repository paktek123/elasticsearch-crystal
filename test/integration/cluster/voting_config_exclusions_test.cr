require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterVotingConfigExclusionsTest
      include Spec

      context "Cluster: VotingConfigExclusions: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Post then delete voting config exclusions" do
          # ES accepts node names that are not in the cluster (recorded as `_absent_`).
          post_response = subject.cluster.post_voting_config_exclusions({:node_names => "no-such-node", :timeout => "1s"})
          post_response.should_not be_nil
          subject.cluster.delete_voting_config_exclusions({:wait_for_removal => "false"})
        end
      end
    end
  end
end
