require "../../spec_helper"

module Elasticsearch
  module Test
    class NodesReloadSecureSettingsTest
      include Spec

      context "Nodes: ReloadSecureSettings: " do
        subject = Elasticsearch::Test.client

        it "Reload secure settings" do
          subject.nodes.reload_secure_settings
        end
      end
    end
  end
end
