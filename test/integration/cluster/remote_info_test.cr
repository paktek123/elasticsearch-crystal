require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterRemoteInfoTest
      include Spec

      context "Cluster: RemoteInfo: " do
        subject = Elasticsearch::Test.client

        it "Get remote cluster info" do
          subject.cluster.remote_info
        end
      end
    end
  end
end
