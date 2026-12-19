require "../../spec_helper"

module Elasticsearch
  module Test
    class ClusterPutSettingsTest
      include Spec

      context "Cluster: Put Settings: " do
        subject = Elasticsearch::Test.client

        Spec.after_each do
          subject.cluster.put_settings({:body => {"transient" => {"cluster.routing.allocation.enable" => "all"}}})
        end

        it "Put settings" do
          subject.cluster.put_settings({:body => {"transient" => {"cluster.routing.allocation.enable" => "none"}}})
        end
      end
    end
  end
end
