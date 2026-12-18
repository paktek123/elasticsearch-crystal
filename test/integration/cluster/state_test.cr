require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterStateTest
      include Spec

      context "Cluster: State: " do
        subject = Elasticsearch::Test.client

        it "Get cluster state" do
          subject.cluster.state
        end
      end
    end
  end
end
