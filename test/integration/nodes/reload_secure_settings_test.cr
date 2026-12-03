require "../../spec_helper"

module Elasticsearch
  module Test
    class NodesReloadSecureSettingsTest
      include Spec

      context "Nodes: ReloadSecureSettings: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "Reload secure settings" do
          subject.nodes.reload_secure_settings
        end
      end
    end
  end
end
