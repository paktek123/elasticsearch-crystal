require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterInfoTest
      include Spec

      context "Cluster: Info: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Get cluster info" do
          subject.cluster.info({:target => "_all"})
          subject.cluster.info({:target => "http"})
        end
      end
    end
  end
end
