require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterStatsTest
      include Spec

      context "Cluster: Stats: " do
        subject = Elasticsearch::Test.client

        it "Get cluster stats" do
          subject.cluster.stats
        end
      end
    end
  end
end
