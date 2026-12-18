require "../../spec_helper"

module Elasticsearch
  module Test
    class MigrationGetFeatureUpgradeStatusTest
      include Spec

      context "Migration: Get Feature Upgrade Status: " do
        subject = Elasticsearch::Test::Client.new({:host => "localhost", :port => 9250})

        it "returns the upgrade status" do
          subject.migration.get_feature_upgrade_status.to_json.should contain("migration_status")
        end
      end
    end
  end
end
