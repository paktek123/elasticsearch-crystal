require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterHealthTest
      include Spec

      context "Cluster: Health: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.indices.delete({:index => "test", :ignore => 404})
        end

        it "Get cluster health" do
          subject.indices.create({:index => "test", :body => {"settings" => {"number_of_replicas" => 0}}})
          subject.cluster.health({:wait_for_status => "green"})
        end
      end
    end
  end
end
